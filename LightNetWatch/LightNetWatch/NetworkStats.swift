import Foundation

struct InterfaceBytes {
    let name: String
    let bytesIn: UInt64
    let bytesOut: UInt64
}

enum NetworkStats {
    static func readInterfaceBytes() -> [String: InterfaceBytes] {
        var results: [String: InterfaceBytes] = [:]
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>? = nil

        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else {
            return results
        }
        defer { freeifaddrs(ifaddrPtr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let iface = current.pointee
            let name = String(cString: iface.ifa_name)

            if (iface.ifa_flags & UInt32(IFF_LOOPBACK)) != 0 {
                ptr = iface.ifa_next
                continue
            }

            if iface.ifa_addr.pointee.sa_family == UInt8(AF_LINK),
               let dataPtr = iface.ifa_data {
                let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                let bytesIn = UInt64(data.ifi_ibytes)
                let bytesOut = UInt64(data.ifi_obytes)
                results[name] = InterfaceBytes(name: name, bytesIn: bytesIn, bytesOut: bytesOut)
            }

            ptr = iface.ifa_next
        }

        return results
    }

    static func pickPrimaryInterface(from map: [String: InterfaceBytes]) -> InterfaceBytes? {
        if let en0 = map["en0"] { return en0 }
        if let en1 = map["en1"] { return en1 }
        return map.values.first
    }
}
