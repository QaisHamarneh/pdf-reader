import PDFKit

/// Named destinations read from the file itself, for the links PDFKit
/// leaves without a page.
///
/// PDFKit looks a name up in the catalog's `/Names /Dests` tree by
/// descending into the first kid whose `/Limits` span it, and never
/// backtracks. When the tree is out of order (as in files assembled from
/// two documents, where a signing or merging tool puts the front matter's
/// leaf, `Doc-Start`…`page.i`, before the body's), most names are looked
/// for in the wrong leaf, and the citation, figure and footnote links that
/// use them go nowhere ("The link uses an action (GoTo) that isn't
/// supported"). This reads
/// every entry of the tree (as pdf.js falls back to doing), and of the
/// older catalog `/Dests` dictionary, and looks up the name the link itself
/// carries. It reads only the open document.
final class NamedDestinations {
    /// The name a link's `/D` or `/Dest` gives: a string looks in the name
    /// tree, a name object in the catalog's `/Dests` dictionary.
    enum Key: Hashable {
        case string(Data)
        case name(String)
    }

    private static let cache = NSMapTable<PDFDocument, NamedDestinations>.weakToStrongObjects()

    /// Where a link annotation's named destination points, read from the
    /// file; nil if it names none, or names one that isn't in the file.
    static func destination(of annotation: PDFAnnotation) -> PDFDestination? {
        guard let page = annotation.page, let document = page.document else { return nil }
        let index: NamedDestinations
        if let cached = cache.object(forKey: document) {
            index = cached
        } else {
            guard let built = NamedDestinations(document: document) else { return nil }
            cache.setObject(built, forKey: document)
            index = built
        }
        guard let key = index.key(of: annotation, on: page) else { return nil }
        return index.destination(for: key)
    }

    private weak var document: PDFDocument?
    /// Kept so the object references below stay valid.
    private let reference: CGPDFDocument
    private var entries: [Key: CGPDFObjectRef] = [:]
    private var pageIndices: [CGPDFDictionaryRef: Int] = [:]
    /// Each page's links in file order: their rectangle and the name they carry.
    private var linksByPage: [CGPDFDictionaryRef: [(rect: CGRect, key: Key)]] = [:]

    init?(document: PDFDocument) {
        guard let reference = document.documentRef, let catalog = reference.catalog else { return nil }
        self.document = document
        self.reference = reference
        for index in 0..<document.pageCount {
            if let dictionary = document.page(at: index)?.pageRef?.dictionary { pageIndices[dictionary] = index }
        }
        var names: CGPDFDictionaryRef?
        var tree: CGPDFDictionaryRef?
        if CGPDFDictionaryGetDictionary(catalog, "Names", &names), let names,
           CGPDFDictionaryGetDictionary(names, "Dests", &tree), let tree {
            var visited: Set<CGPDFDictionaryRef> = []
            collect(tree, depth: 0, visited: &visited)
        }
        var dests: CGPDFDictionaryRef?
        if CGPDFDictionaryGetDictionary(catalog, "Dests", &dests), let dests {
            CGPDFDictionaryApplyBlock(dests, { key, value, _ in
                let name = Key.name(String(cString: key))
                if self.entries[name] == nil { self.entries[name] = value }
                return true
            }, nil)
        }
    }

    /// Every entry under a name-tree node, whatever its `/Limits` say. The
    /// first entry for a name wins. Cycles and absurd depths are cut off.
    private func collect(_ node: CGPDFDictionaryRef, depth: Int, visited: inout Set<CGPDFDictionaryRef>) {
        guard depth < 64, visited.insert(node).inserted else { return }
        var pairs: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(node, "Names", &pairs), let pairs {
            let count = CGPDFArrayGetCount(pairs)
            var index = 0
            while index + 1 < count {
                var string: CGPDFStringRef?
                var value: CGPDFObjectRef?
                if CGPDFArrayGetString(pairs, index, &string), let string,
                   CGPDFArrayGetObject(pairs, index + 1, &value), let value {
                    let key = Key.string(Self.bytes(of: string))
                    if entries[key] == nil { entries[key] = value }
                }
                index += 2
            }
        }
        var kids: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(node, "Kids", &kids), let kids {
            for index in 0..<CGPDFArrayGetCount(kids) {
                var kid: CGPDFDictionaryRef?
                if CGPDFArrayGetDictionary(kids, index, &kid), let kid { collect(kid, depth: depth + 1, visited: &visited) }
            }
        }
    }

    // MARK: Matching PDFKit's annotation to the file's

    /// The name a link carries. PDFKit doesn't expose it, so the link is
    /// found in the page's `/Annots` by its rectangle; links sharing one
    /// rectangle are told apart by their order.
    private func key(of annotation: PDFAnnotation, on page: PDFPage) -> Key? {
        guard let pageDictionary = page.pageRef?.dictionary else { return nil }
        let links = links(on: pageDictionary)
        let bounds = annotation.bounds
        let candidates = links.filter { Self.matches($0.rect, bounds) }
        guard let first = candidates.first else { return nil }
        if candidates.allSatisfy({ $0.key == first.key }) { return first.key }
        let sameBounds = page.annotations.filter { $0.type == "Link" && Self.matches($0.bounds, bounds) }
        guard let ordinal = sameBounds.firstIndex(where: { $0 === annotation }), ordinal < candidates.count else { return nil }
        return candidates[ordinal].key
    }

    private static func matches(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 0.5 && abs(a.minY - b.minY) < 0.5 && abs(a.maxX - b.maxX) < 0.5 && abs(a.maxY - b.maxY) < 0.5
    }

    private func links(on page: CGPDFDictionaryRef) -> [(rect: CGRect, key: Key)] {
        if let cached = linksByPage[page] { return cached }
        var links: [(rect: CGRect, key: Key)] = []
        var annots: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(page, "Annots", &annots), let annots {
            for index in 0..<CGPDFArrayGetCount(annots) {
                var annotation: CGPDFDictionaryRef?
                guard CGPDFArrayGetDictionary(annots, index, &annotation), let annotation,
                      Self.name(of: "Subtype", in: annotation) == "Link",
                      let rect = Self.rect(of: annotation), let key = Self.destinationKey(of: annotation) else { continue }
                links.append((rect, key))
            }
        }
        linksByPage[page] = links
        return links
    }

    /// The name in a link's GoTo action, or in its `/Dest` when it has no action.
    private static func destinationKey(of annotation: CGPDFDictionaryRef) -> Key? {
        var object: CGPDFObjectRef?
        var action: CGPDFDictionaryRef?
        if CGPDFDictionaryGetDictionary(annotation, "A", &action), let action {
            guard name(of: "S", in: action) == "GoTo", CGPDFDictionaryGetObject(action, "D", &object) else { return nil }
        } else {
            guard CGPDFDictionaryGetObject(annotation, "Dest", &object) else { return nil }
        }
        guard let object else { return nil }
        var string: CGPDFStringRef?
        if CGPDFObjectGetValue(object, .string, &string), let string { return .string(bytes(of: string)) }
        var name: UnsafePointer<CChar>?
        if CGPDFObjectGetValue(object, .name, &name), let name { return .name(String(cString: name)) }
        return nil
    }

    // MARK: Resolving

    /// A destination as PDFKit would build it: the page, and for `/XYZ` its
    /// left and top. PDFKit gives every other fit type an unspecified
    /// point (M0b Q7), so they do here too, and land on the page's top.
    private func destination(for key: Key) -> PDFDestination? {
        guard let document, var value = entries[key] else { return nil }
        // A dictionary holds the destination under /D.
        var dictionary: CGPDFDictionaryRef?
        if CGPDFObjectGetValue(value, .dictionary, &dictionary), let dictionary {
            var inner: CGPDFObjectRef?
            guard CGPDFDictionaryGetObject(dictionary, "D", &inner), let inner else { return nil }
            value = inner
        }
        var array: CGPDFArrayRef?
        guard CGPDFObjectGetValue(value, .array, &array), let array, CGPDFArrayGetCount(array) >= 1 else { return nil }
        var pageDictionary: CGPDFDictionaryRef?
        var pageNumber: CGPDFInteger = 0
        let pageIndex: Int?
        if CGPDFArrayGetDictionary(array, 0, &pageDictionary), let pageDictionary {
            pageIndex = pageIndices[pageDictionary]
        } else if CGPDFArrayGetInteger(array, 0, &pageNumber) {
            // Not allowed in a local destination, but some producers write it.
            pageIndex = Int(pageNumber)
        } else {
            pageIndex = nil
        }
        guard let pageIndex, pageIndex >= 0, pageIndex < document.pageCount, let page = document.page(at: pageIndex) else { return nil }
        let unspecified = kPDFDestinationUnspecifiedValue
        var point = CGPoint(x: unspecified, y: unspecified)
        var fit: UnsafePointer<CChar>?
        if CGPDFArrayGetName(array, 1, &fit), let fit, String(cString: fit) == "XYZ" {
            var left: CGPDFReal = 0
            var top: CGPDFReal = 0
            if CGPDFArrayGetNumber(array, 2, &left) { point.x = left }
            if CGPDFArrayGetNumber(array, 3, &top) { point.y = top }
        }
        return PDFDestination(page: page, at: point)
    }

    // MARK: Reading

    private static func bytes(of string: CGPDFStringRef) -> Data {
        guard let pointer = CGPDFStringGetBytePtr(string) else { return Data() }
        return Data(bytes: pointer, count: CGPDFStringGetLength(string))
    }

    private static func name(of key: String, in dictionary: CGPDFDictionaryRef) -> String? {
        var value: UnsafePointer<CChar>?
        guard CGPDFDictionaryGetName(dictionary, key, &value), let value else { return nil }
        return String(cString: value)
    }

    private static func rect(of annotation: CGPDFDictionaryRef) -> CGRect? {
        var array: CGPDFArrayRef?
        guard CGPDFDictionaryGetArray(annotation, "Rect", &array), let array, CGPDFArrayGetCount(array) == 4 else { return nil }
        var values = [CGPDFReal](repeating: 0, count: 4)
        for index in 0..<4 {
            guard CGPDFArrayGetNumber(array, index, &values[index]) else { return nil }
        }
        return CGRect(x: values[0], y: values[1], width: values[2] - values[0], height: values[3] - values[1]).standardized
    }
}
