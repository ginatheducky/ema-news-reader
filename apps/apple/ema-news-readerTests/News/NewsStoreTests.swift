//
//  NewsStoreTests.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation
import Testing
@testable import ema_news_reader

struct NewsStoreTests {
    @MainActor
    @Test func keepsPreviousFeedWhenRefreshFails() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let failingURL = try #require(URL(string: "https://example.com/offline"))
        let client = EMAClient(request: { requestedURL in
            if requestedURL == failingURL {
                throw URLError(.notConnectedToInternet)
            }
            return (Data(json.utf8), response)
        })
        
        let firstCheck = Date(timeIntervalSince1970: 1_000)
        var currentTime = firstCheck
        
        let store = NewsStore(loader: NewsFeedLoader(client: client), now: { currentTime })
        
        await store.refresh(from: url)
        
        let originalItem = try #require(store.feed?.items.first)
        #expect(store.lastError == nil)
        #expect(store.lastSuccessfulCheck == firstCheck)
        
        currentTime = firstCheck.addingTimeInterval(60)
        await store.refresh(from: failingURL)
        
        #expect(store.feed?.items.first?.title == originalItem.title)
        #expect((store.lastError as? URLError)?.code == .notConnectedToInternet)
        #expect(!store.isLoading)
        #expect(store.lastSuccessfulCheck == firstCheck)
    }
    
    
    @MainActor
    @Test func showsLoadingWhileFirstRefreshIsInFlight() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let requestStarted = AsyncStream<Void>.makeStream()
        let allowResponse = AsyncStream<Void>.makeStream()
        
        let client = EMAClient(request: { _ in
            requestStarted.continuation.yield(())
            
            var release = allowResponse.stream.makeAsyncIterator()
            _ = await release.next()
            
            return (Data(json.utf8), response)
        })
        let store = NewsStore(loader: NewsFeedLoader(client: client))
        
        let refresh = Task {
            await store.refresh(from: url)
        }
        
        var started = requestStarted.stream.makeAsyncIterator()
        _ = await started.next()
        
        #expect(store.isLoading)
        #expect(store.feed == nil)
        
        allowResponse.continuation.yield(())
        await refresh.value
        
        #expect(!store.isLoading)
        #expect(store.feed?.items.first?.title == "Example news")
    }
    
    @MainActor
    @Test func becomesDueOnlyAfterOneHour() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let client = EMAClient(request: { requestedURL in
            return (Data(json.utf8), response)
        })
        
        let firstCheck = Date(timeIntervalSince1970: 1_000)
        var currentTime = firstCheck
        let store = NewsStore(loader: NewsFeedLoader(client: client), now: { currentTime })
        
        // before the first load shouldRefresh() should be true
        #expect(store.shouldRefresh())
        
        await store.refresh(from: url)
        
        //immediately after successful load shouldRefresh() should be false
        #expect(store.lastSuccessfulCheck == firstCheck)
        #expect(!store.shouldRefresh())
        
        // after advancing 3600 secs shouldRefresh() should be false
        currentTime = firstCheck.addingTimeInterval(3_600)
        #expect(!store.shouldRefresh())
        
        // after advancing 3601 secs shouldRefresh() should be true
        currentTime = firstCheck.addingTimeInterval(3_601)
        #expect(store.shouldRefresh())
    }
    
    @MainActor
    @Test func automaticRefreshSkipsFreshFeedButManualRefreshRuns() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let client = EMAClient(request: { requestedURL in
            return (Data(json.utf8), response)
        })
        
        let firstCheck = Date(timeIntervalSince1970: 1_000)
        var currentTime = firstCheck
        let store = NewsStore(loader: NewsFeedLoader(client: client), now: { currentTime })
        
        // With no feed yet, automatic refresh loads it.
        await store.refreshIfNeeded(from: url)
        #expect(store.lastSuccessfulCheck == firstCheck)
        
        currentTime = firstCheck.addingTimeInterval(60)
        
        // The feed is still fresh, so automatic refresh skips it.
        await store.refreshIfNeeded(from: url)
        #expect(store.lastSuccessfulCheck == firstCheck)
        
        // Manual refresh runs even though the feed is fresh.
        await store.refresh(from: url)
        #expect(store.lastSuccessfulCheck == currentTime)
    }
    
    @MainActor
    @Test func ignoresSecondRefreshWhileRequestIsInFlight() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let duplicateURL = try #require(URL(string: "https://example.com/duplicate"))
        
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let requestStarted = AsyncStream<Void>.makeStream()
        let allowResponse = AsyncStream<Void>.makeStream()
        
        let client = EMAClient(request: { requestedURL in
            if requestedURL == duplicateURL {
                throw URLError(.badURL)
            }
            
            requestStarted.continuation.yield(())
            
            var release = allowResponse.stream.makeAsyncIterator()
            _ = await release.next()
            
            return (Data(json.utf8), response)
        })
        let store = NewsStore(loader: NewsFeedLoader(client: client))
        
        let refresh = Task {
            await store.refresh(from: url)
        }
        
        var started = requestStarted.stream.makeAsyncIterator()
        _ = await started.next()
        
        await store.refresh(from: duplicateURL)
        #expect(store.lastError == nil)
        #expect(store.isLoading)
        #expect(store.feed == nil)
        
        allowResponse.continuation.yield(())
        await refresh.value
        
        #expect(!store.isLoading)
        #expect(store.feed?.items.first?.title == "Example news")
    }
    
    @MainActor
    @Test func keepsPreviousFeedWhenRefreshIsCancelled() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let failingURL = try #require(URL(string: "https://example.com/offline"))
        let client = EMAClient(request: { requestedURL in
            if requestedURL == failingURL {
                throw CancellationError()
            }
            return (Data(json.utf8), response)
        })
        
        let firstCheck = Date(timeIntervalSince1970: 1_000)
        var currentTime = firstCheck
        
        let store = NewsStore(loader: NewsFeedLoader(client: client), now: { currentTime })
        
        await store.refresh(from: url)
        
        let originalItem = try #require(store.feed?.items.first)
        #expect(store.lastError == nil)
        #expect(store.lastSuccessfulCheck == firstCheck)
        
        currentTime = firstCheck.addingTimeInterval(60)
        await store.refresh(from: failingURL)
        
        #expect(store.feed?.items.first?.title == originalItem.title)
        #expect(store.lastError == nil)
        #expect(!store.isLoading)
        #expect(store.lastSuccessfulCheck == firstCheck)
    }
    
    
    @MainActor
    @Test func successfulRefreshSavesSnapshot() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let client = EMAClient(request: { _ in
            (Data(json.utf8), response)
        })
        
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL)}
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let checkedAt = Date(timeIntervalSince1970: 1_000)
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            now: { checkedAt },
            snapshotStore: snapshotStore
        )
        
        await store.refresh(from: url)
        
        let loadedSnapshot = try await snapshotStore.load()
        let savedSnapshot = try #require(loadedSnapshot)
        let savedArticle = try #require(savedSnapshot.items.first)
        
        #expect(savedArticle.title == "Example news")
        #expect(savedSnapshot.exportTimestamp == "2026-11-08T18:02:08Z")
        #expect(savedSnapshot.lastSuccessfulCheck == checkedAt)
        #expect(store.lastSaveError == nil)
    }
    
    
    @MainActor
    @Test func keepsDownloadedFeedWhenSnapshotSaveFails() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let client = EMAClient(request: { _ in
            (Data(json.utf8), response)
        })
        
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString)", isDirectory: true)
        let fileURL = missingDirectory.appendingPathComponent("news-snapshot.json")
        defer { try? FileManager.default.removeItem(at: missingDirectory) }
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let checkedAt = Date(timeIntervalSince1970: 1_000)
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            now: { checkedAt },
            snapshotStore: snapshotStore
        )
        
        await store.refresh(from: url)
        
        let article = try #require(store.feed?.items.first)
        
        #expect(article.title == "Example news")
        #expect(store.lastSuccessfulCheck == checkedAt)
        #expect(store.lastError == nil)
        #expect(store.lastSaveError != nil)
        #expect(store.isLoading == false)

    }
    
    @MainActor
    @Test func restoresSavedFeedWithoutDownloading() async throws {
        // Prepare one saved article and snapshot.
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
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let snapshot = NewsFeedSnapshot(
            schemaVersion: 1,
            items: [item],
            exportTimestamp: "2026-11-08T18:02:08Z",
            totalRecords: 2,
            lastSuccessfulCheck: Date(timeIntervalSince1970: 0)
        )
        
        try await snapshotStore.save(snapshot)
        
        let client = EMAClient(request: { _ in
            Issue.record("Restoration should not request the network")
            throw URLError(.notConnectedToInternet)
        })
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            snapshotStore: snapshotStore
        )
        
        await store.restoreIfNeeded()
        
        let restoredFeed = try #require(store.feed)
        let restoredArticle = try #require(restoredFeed.items.first)
        
        #expect(restoredFeed.items.count == 1)
        #expect(restoredArticle.title == item.title)
        #expect(restoredFeed.meta.totalRecords == snapshot.totalRecords)
        #expect(restoredFeed.meta.timestamp == snapshot.exportTimestamp)
        #expect(store.lastSuccessfulCheck == snapshot.lastSuccessfulCheck)
        #expect(store.lastRestoreError == nil)
    }
    
    @MainActor
    @Test func missingSnapshotLeavesStoreEmptyWithoutError() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let client = EMAClient(request: { _ in
            Issue.record("Restoration should not request the network")
            throw URLError(.notConnectedToInternet)
        })
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            snapshotStore: snapshotStore
        )
        
        await store.restoreIfNeeded()
        
        #expect(store.feed == nil)
        #expect(store.lastSuccessfulCheck == nil)
        #expect(store.lastRestoreError == nil)
    }
    
    @MainActor
    @Test func corruptSnapshotLeavesStoreEmptyAndRecordsRestoreError() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let client = EMAClient(request: { _ in
            Issue.record("Restoration should not request the network")
            throw URLError(.notConnectedToInternet)
        })
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            snapshotStore: snapshotStore
        )
        
        try Data("not JSON".utf8).write(to: fileURL)
        
        await store.restoreIfNeeded()
        
        #expect(store.feed == nil)
        #expect(store.lastSuccessfulCheck == nil)
        #expect(store.lastRestoreError is DecodingError)
    }
    
    @MainActor
    @Test func restorationDoesNotRetryAfterMissingFile() async throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let client = EMAClient(request: { _ in
            Issue.record("Restoration should not request the network")
            throw URLError(.notConnectedToInternet)
        })
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            snapshotStore: snapshotStore
        )
        
        await store.restoreIfNeeded()
        
        #expect(store.feed == nil)
        #expect(store.lastSuccessfulCheck == nil)
        #expect(store.lastRestoreError == nil)
        
        try Data("not JSON".utf8).write(to: fileURL)
        await store.restoreIfNeeded()
        
        #expect(store.lastRestoreError == nil)
    }
    
    
    @MainActor
    @Test func restorationDoesNotReplaceDownloadedFeed() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let client = EMAClient(request: { _ in
            (Data(json.utf8), response)
        })
        
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("news-snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL)}
        
        let snapshotStore = NewsFeedSnapshotStore(fileURL: fileURL)
        let checkedAt = Date(timeIntervalSince1970: 1_000)
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            now: { checkedAt },
            snapshotStore: snapshotStore
        )
        
        await store.refresh(from: url)
        
        let olderSnapshot = NewsFeedSnapshot(
            items: [],
            exportTimestamp: "2026-11-01T00:00:00Z",
            totalRecords: 0,
            lastSuccessfulCheck: checkedAt.addingTimeInterval(-3_600)
        )
        
        let data = try JSONEncoder().encode(olderSnapshot)
        try data.write(to: fileURL, options: .atomic)
        
        await store.restoreIfNeeded()
        
        #expect(store.feed?.items.first?.title == "Example news")
        #expect(store.lastSuccessfulCheck == checkedAt)
        #expect(store.lastRestoreError == nil)
    }
    
    @MainActor
    @Test func refreshWinsWhenRestorationFinishesLater() async throws {
        let url = try #require(URL(string: "https://example.com/news"))
        let json = """
        {
          "meta": {
            "total_records": 1,
            "timestamp": "2026-11-08T18:02:08Z"
          },
          "data": [
            {
              "title": "Example news",
              "press_release": "Yes",
              "related_medicine_referral": "",
              "categories": "Veterinary; Human; ",
              "topics": "",
              "news_summary": "Example summary",
              "first_published_date": "06/11/2026",
              "last_updated_date": "",
              "news_url": "https://www.ema.europa.eu/en/news/example"
            }
          ]
        }
        """
        
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        ))
        
        let client = EMAClient(request: { _ in
            (Data(json.utf8), response)
        })

        let snapshotStore = ControlledNewsSnapshotStore()
        let checkedAt = Date(timeIntervalSince1970: 1_000)
        
        let store = NewsStore(
            loader: NewsFeedLoader(client: client),
            now: { checkedAt },
            snapshotStore: snapshotStore
        )
        
        let olderSnapshot = NewsFeedSnapshot(
            items: [],
            exportTimestamp: "2026-11-01T00:00:00Z",
            totalRecords: 0,
            lastSuccessfulCheck: checkedAt.addingTimeInterval(-3_600)
        )
        
        let restoration = Task {
            await store.restoreIfNeeded()
        }
        
        await snapshotStore.waitUntilLoadingStarts()
        await store.refresh(from: url)
        
        await snapshotStore.finishLoading(with: olderSnapshot)
        await restoration.value
        
        let article = store.feed?.items.first
        
        #expect(article?.title == "Example news")
        #expect(store.lastSuccessfulCheck == checkedAt)
        #expect(store.lastError == nil)
        #expect(store.lastRestoreError == nil)
        
    }

}

private actor ControlledNewsSnapshotStore: NewsFeedSnapshotStoring {
    private var loadContinuation: CheckedContinuation<NewsFeedSnapshot?, Never>?
    private var hasStartedLoading = false
    private var startedContinuation: CheckedContinuation<Void, Never>?
    
    func load() async throws -> NewsFeedSnapshot? {
        await withCheckedContinuation { continuation in
            loadContinuation = continuation
            hasStartedLoading = true
            startedContinuation?.resume()
            startedContinuation = nil
        }
    }
    
    func save(_ snapshot: NewsFeedSnapshot) async throws {
        // This fake does not write files.
    }
    
    func finishLoading(with snapshot: NewsFeedSnapshot?) {
        loadContinuation?.resume(returning: snapshot)
        loadContinuation = nil
    }
    
    func waitUntilLoadingStarts() async {
        guard !hasStartedLoading else { return }
        
        await withCheckedContinuation { continuation in
            startedContinuation = continuation
        }
    }
}
