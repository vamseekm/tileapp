//
//  ThumbnailCacheService.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit

actor ThumbnailCacheService {
    static let shared = ThumbnailCacheService()
    
    private var cache: [String: [WindowThumbnail]] = [:]
    
    private init() {}
    
    func getThumbnails(for appID: String) -> [WindowThumbnail]? {
        return cache[appID]
    }
    
    func saveThumbnails(for appID: String, thumbnails: [WindowThumbnail]) {
        cache[appID] = thumbnails
    }
    
    func updateThumbnail(for appID: String, thumbnail: WindowThumbnail) {
        if var thumbnails = cache[appID] {
            if let index = thumbnails.firstIndex(where: { $0.id == thumbnail.id }) {
                thumbnails[index] = thumbnail
            } else {
                thumbnails.append(thumbnail)
            }
            cache[appID] = thumbnails
        } else {
            cache[appID] = [thumbnail]
        }
    }
    
    func clearCache() {
        cache.removeAll()
    }
}
