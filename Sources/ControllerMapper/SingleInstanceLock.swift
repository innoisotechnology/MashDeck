import Darwin
import Foundation

/// Prevents an app bundle and a loose debug mapper from handling the same
/// controller simultaneously. The kernel releases the lock automatically if
/// the owning process exits or crashes.
final class SingleInstanceLock {
    private let fileDescriptor: Int32

    init?() {
        let path = "/tmp/com.innoiso.mashdeck-\(getuid()).lock"
        let descriptor = open(path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { return nil }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(descriptor)
            return nil
        }

        fileDescriptor = descriptor
        _ = ftruncate(descriptor, 0)
        _ = lseek(descriptor, 0, SEEK_SET)
        let owner = "\(getpid())\n"
        owner.withCString { pointer in
            _ = write(descriptor, pointer, strlen(pointer))
        }
    }

    deinit {
        _ = flock(fileDescriptor, LOCK_UN)
        close(fileDescriptor)
    }
}
