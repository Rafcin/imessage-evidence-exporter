import Foundation
import SQLite3

final class SQLiteDatabase {
    private var database: OpaquePointer?

    init(path: String) throws {
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX
        let result = sqlite3_open_v2(path, &database, flags, nil)

        guard result == SQLITE_OK else {
            let message = database.map { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
            if message.localizedCaseInsensitiveContains("authorization denied") {
                throw MessagesAccessError.fullDiskAccessRequired(URL(fileURLWithPath: path))
            }
            throw SQLiteError.openFailed(message)
        }
    }

    deinit {
        sqlite3_close(database)
    }

    func tableColumns(_ table: String) throws -> Set<String> {
        var columns = Set<String>()

        try forEachRow("PRAGMA table_info(\(table))") { row in
            if let name = row.string("name") {
                columns.insert(name)
            }
        }

        return columns
    }

    func query(_ sql: String, bindings: [SQLiteBinding] = []) throws -> [SQLiteRow] {
        var rows: [SQLiteRow] = []

        try forEachRow(sql, bindings: bindings) { row in
            rows.append(row)
        }

        return rows
    }

    func forEachRow(
        _ sql: String,
        bindings: [SQLiteBinding] = [],
        _ block: (SQLiteRow) throws -> Void
    ) throws {
        guard let database else {
            throw SQLiteError.databaseClosed
        }

        var statement: OpaquePointer?
        let prepareResult = sqlite3_prepare_v2(database, sql, -1, &statement, nil)

        guard prepareResult == SQLITE_OK, let statement else {
            throw SQLiteError.prepareFailed(String(cString: sqlite3_errmsg(database)), sql)
        }

        defer {
            sqlite3_finalize(statement)
        }

        try bind(bindings, to: statement)

        while true {
            let stepResult = sqlite3_step(statement)

            if stepResult == SQLITE_ROW {
                try block(row(from: statement))
            } else if stepResult == SQLITE_DONE {
                break
            } else {
                throw SQLiteError.stepFailed(String(cString: sqlite3_errmsg(database)), sql)
            }
        }
    }

    private func bind(_ bindings: [SQLiteBinding], to statement: OpaquePointer) throws {
        for (index, binding) in bindings.enumerated() {
            let sqliteIndex = Int32(index + 1)
            let result: Int32

            switch binding {
            case let .int(value):
                result = sqlite3_bind_int64(statement, sqliteIndex, value)
            case let .text(value):
                result = sqlite3_bind_text(statement, sqliteIndex, value, -1, SQLITE_TRANSIENT)
            case .null:
                result = sqlite3_bind_null(statement, sqliteIndex)
            }

            guard result == SQLITE_OK else {
                throw SQLiteError.bindFailed(index + 1)
            }
        }
    }

    private func row(from statement: OpaquePointer) -> SQLiteRow {
        var values: [String: SQLiteValue] = [:]

        for columnIndex in 0..<sqlite3_column_count(statement) {
            let name = String(cString: sqlite3_column_name(statement, columnIndex))
            values[name] = value(from: statement, columnIndex: columnIndex)
        }

        return SQLiteRow(values: values)
    }

    private func value(from statement: OpaquePointer, columnIndex: Int32) -> SQLiteValue {
        switch sqlite3_column_type(statement, columnIndex) {
        case SQLITE_INTEGER:
            return .int(sqlite3_column_int64(statement, columnIndex))
        case SQLITE_FLOAT:
            return .double(sqlite3_column_double(statement, columnIndex))
        case SQLITE_TEXT:
            guard let text = sqlite3_column_text(statement, columnIndex) else {
                return .null
            }
            return .text(String(cString: text))
        case SQLITE_BLOB:
            let count = sqlite3_column_bytes(statement, columnIndex)
            guard count > 0, let bytes = sqlite3_column_blob(statement, columnIndex) else {
                return .blob(Data())
            }
            return .blob(Data(bytes: bytes, count: Int(count)))
        default:
            return .null
        }
    }
}

enum SQLiteBinding {
    case int(Int64)
    case text(String)
    case null
}

struct SQLiteRow {
    let values: [String: SQLiteValue]

    func string(_ key: String) -> String? {
        switch values[key] {
        case let .text(value):
            return value
        case let .int(value):
            return String(value)
        case let .double(value):
            return String(value)
        case .blob, .null, .none:
            return nil
        }
    }

    func int64(_ key: String) -> Int64? {
        switch values[key] {
        case let .int(value):
            return value
        case let .text(value):
            return Int64(value)
        case let .double(value):
            return Int64(value)
        case .blob, .null, .none:
            return nil
        }
    }

    func blob(_ key: String) -> Data? {
        switch values[key] {
        case let .blob(value):
            return value
        default:
            return nil
        }
    }
}

enum SQLiteValue {
    case null
    case int(Int64)
    case double(Double)
    case text(String)
    case blob(Data)
}

enum SQLiteError: LocalizedError {
    case openFailed(String)
    case databaseClosed
    case prepareFailed(String, String)
    case bindFailed(Int)
    case stepFailed(String, String)

    var errorDescription: String? {
        switch self {
        case let .openFailed(message):
            return "Could not open SQLite database: \(message)"
        case .databaseClosed:
            return "SQLite database is closed."
        case let .prepareFailed(message, _):
            return "Could not prepare SQLite statement: \(message)"
        case let .bindFailed(index):
            return "Could not bind SQLite parameter \(index)."
        case let .stepFailed(message, _):
            return "Could not read SQLite rows: \(message)"
        }
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
