//
//  NewsFeedSnapshotTests.swift
//  ema-news-reader
//
//  Created by christina on 15.11.26.
//

import Foundation
import Testing
@testable import ema_news_reader

struct NewsFeedSnapshotTests {
    
    @MainActor
    @Test func roundTripsNewsFeedSnapshot() throws {
        let item = NewsItem(
            title: "Older article",
            pressRelease: false,
            relatedMedicineReferral: [],
            categories: ["Human"],
            topics: ["Safety"],
            newsSummary: nil,
            firstPublishedDate: Date(timeIntervalSince1970: 0),
            lastUpdatedDate: nil,
            newsURL: try #require(URL(string: "https://example.com/news/older"))
        )
        
        let snapshot = NewsFeedSnapshot(
            items: [item],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 2,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 0)
        )
        
        let data = try JSONEncoder().encode(snapshot)
        let restored = try JSONDecoder().decode(NewsFeedSnapshot.self, from: data)
        
        #expect(restored.schemaVersion == snapshot.schemaVersion)
        #expect(restored.exportTimestamp == snapshot.exportTimestamp)
        #expect(restored.lastSuccessfulCheck == snapshot.lastSuccessfulCheck)
        #expect(restored.totalRecords == snapshot.totalRecords)
        #expect(restored.items.count == 1)
        
        let restoredArticle = try #require(restored.items.first)
        
        #expect(restoredArticle.title == "Older article")
        #expect(restoredArticle.newsURL == URL(string: "https://example.com/news/older"))
        #expect(restoredArticle.newsSummary == nil)
        
    }
    
    
    @MainActor
    @Test func rejectsUnsupportedSnapshotVersion() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        let snapshot = NewsFeedSnapshot(
            schemaVersion: 2,
            items: [],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 0,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 0)
        )
        
        try await store.save(snapshot)
        
        await #expect(throws: NewsFeedSnapshotStore.SnapshotError.unsupportedVersion(2)) {
            try await store.load()
        }
    }
    
    @MainActor
    @Test func returnsNilWhenSnapshotFileIsMissing() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        let snapshot = try await store.load()
        #expect(snapshot == nil)
    }
    
    @MainActor
    @Test func loadsSavedVersionOneSnapshot() async throws {
        let item = NewsItem(
            title: "Older article",
            pressRelease: false,
            relatedMedicineReferral: [],
            categories: ["Human"],
            topics: ["Safety"],
            newsSummary: nil,
            firstPublishedDate: Date(timeIntervalSince1970: 0),
            lastUpdatedDate: nil,
            newsURL: try #require(URL(string: "https://example.com/news/older"))
        )
        
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        let snapshot = NewsFeedSnapshot(
            schemaVersion: 1,
            items: [item],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 1,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 0)
        )
        
        try await store.save(snapshot)
        
        let loadedSnapshot = try await store.load()
        let restored = try #require(loadedSnapshot)
        
        #expect(restored.schemaVersion == snapshot.schemaVersion)
        #expect(restored.exportTimestamp == snapshot.exportTimestamp)
        #expect(restored.lastSuccessfulCheck == snapshot.lastSuccessfulCheck)
        #expect(restored.items.count == 1)
        
        let restoredItem = try #require(restored.items.first)
        #expect(restoredItem.title == item.title)
    }
    
    
    @MainActor
    @Test func throwsWhenSnapshotFileContainsInvalidJSON() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        try Data("not JSON".utf8).write(to: fileURL)
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        
        await #expect(throws: DecodingError.self) {
            try await store.load()
        }
    }
    
    
    @MainActor
    @Test func throwsWhenSnapshotParentDirectoryIsMissing() async {
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString)", isDirectory: true)
        let fileURL = missingDirectory.appendingPathComponent("news-snapshot.json")
        defer { try? FileManager.default.removeItem(at: missingDirectory) }
        
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        let snapshot = NewsFeedSnapshot(
            schemaVersion: 1,
            items: [],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 1,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 0)
        )
        
        await #expect(throws: CocoaError.self) {
            try await store.save(snapshot)
        }
    }
    
    @MainActor
    @Test func keepsNewerSnapshotWhenOlderSnapshotIsSavedLater() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        
        let newerSnapshot = NewsFeedSnapshot(
            schemaVersion: 1,
            items: [],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 1,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 300)
        )
        
        let olderSnapshot = NewsFeedSnapshot(
            schemaVersion: 1,
            items: [],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 1,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 100)
        )
        
        try await store.save(newerSnapshot)
        try await store.save(olderSnapshot)
        
        let loadedSnapshot = try await store.load()
        let restored = try #require(loadedSnapshot)
        
        #expect(restored.lastSuccessfulCheck == newerSnapshot.lastSuccessfulCheck)
    }

    @MainActor
    @Test func freshSnapshotReplacesAcorruptJSONfile() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        try Data("not JSON".utf8).write(to: fileURL)
        let store = NewsFeedSnapshotStore(fileURL: fileURL)
        
        await #expect(throws: DecodingError.self) {
            try await store.load()
        }
        
        let snapshot = NewsFeedSnapshot(
            schemaVersion: 1,
            items: [],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 1,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 0)
        )
        try await store.save(snapshot)
        
        let loadedSnapshot = try await store.load()
        let restored = try #require(loadedSnapshot)
        
        #expect(restored.lastSuccessfulCheck == snapshot.lastSuccessfulCheck)
    }
}

