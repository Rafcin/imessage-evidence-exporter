import Foundation

final class TextFileWriter {
    private let handle: FileHandle
    private var isClosed = false

    init(url: URL) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        self.handle = try FileHandle(forWritingTo: url)
    }

    func writeLine(_ value: String) throws {
        try write(value + "\n")
    }

    func write(_ value: String) throws {
        guard !isClosed else {
            return
        }

        if let data = value.data(using: .utf8) {
            try handle.write(contentsOf: data)
        }
    }

    func close() throws {
        guard !isClosed else {
            return
        }

        try handle.close()
        isClosed = true
    }

    deinit {
        try? close()
    }
}
