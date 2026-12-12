import Darwin
import Foundation

package enum UpdateHandoff {
    package static let ready: UInt8 = 1
    package static let commit: UInt8 = 2

    package static func send(_ byte: UInt8, to handle: FileHandle) throws {
        _ = fcntl(handle.fileDescriptor, F_SETNOSIGPIPE, 1)
        try handle.write(contentsOf: Data([byte]))
    }

    package static func expect(_ byte: UInt8, from handle: FileHandle, timeout: Int32) throws {
        var descriptor = pollfd(fd: handle.fileDescriptor, events: Int16(POLLIN), revents: 0)
        guard poll(&descriptor, 1, timeout) > 0, try handle.read(upToCount: 1) == Data([byte]) else {
            throw UpdateError.invalidHandoff
        }
    }
}
