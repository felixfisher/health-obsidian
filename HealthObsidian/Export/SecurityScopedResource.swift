//
//  SecurityScopedResource.swift
//  HealthObsidian
//

import Foundation

nonisolated enum SecurityScopedResource {
    static func accessing<T>(_ url: URL, perform: (URL) throws -> T) throws -> T {
        let didStart = url.startAccessingSecurityScopedResource()
        defer {
            if didStart {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard didStart else {
            throw VaultError.securityScopeUnavailable
        }

        return try perform(url)
    }
}
