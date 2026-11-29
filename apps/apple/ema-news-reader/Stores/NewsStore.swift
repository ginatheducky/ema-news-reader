//
//  NewsStore.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation
import Observation

@MainActor
@Observable
final class NewsStore {
    private(set) var feed: LoadedNewsFeed?
    private(set) var lastSuccessfulCheck: Date?
    private(set) var isLoading = false
    private(set) var lastError: (any Error)?
    private(set) var lastSaveError: (any Error)?
    private(set) var lastRestoreError: (any Error)?
    
    private let loader: NewsFeedLoader
    private let now: () -> Date
    private var hasAttemptedRestore = false
    
    private let snapshotStore: (any NewsFeedSnapshotStoring)?
    
    init(
        loader: NewsFeedLoader,
        now: @escaping () -> Date = { Date() },
        snapshotStore: (any NewsFeedSnapshotStoring)? = nil
    ) {
        self.loader = loader
        self.now = now
        self.snapshotStore = snapshotStore
    }
    
    func restoreIfNeeded() async {
        // return if restoration has already been attempted
        guard !hasAttemptedRestore else { return }
        
        // mark restoration as attempted
        hasAttemptedRestore = true
        
        guard let snapshotStore else { return }
        
        do {
            // load and unwrap the snapshot; return if no saved file exists
            guard let snapshot = try await snapshotStore.load() else { return }
            guard feed == nil else { return } // saved news must not overwrite a feed that finished downloading while load() was waiting
            
            let restoredMeta = MetaData(
                totalRecords: snapshot.totalRecords,
                timestamp: snapshot.exportTimestamp
            )
            
            feed = LoadedNewsFeed(
                items: snapshot.items,
                meta: restoredMeta
            )
            
            // restore the saved freshness date
            lastSuccessfulCheck = snapshot.lastSuccessfulCheck
            
        } catch {
            // store the error in lastRestoreError
            lastRestoreError = error
        }
    }
    
    func shouldRefresh() -> Bool {
        guard feed != nil, let checkedAt = lastSuccessfulCheck else {
            return true
        }
        
        let elapsedSeconds = now().timeIntervalSince(checkedAt)
        return elapsedSeconds > 60 * 60
    }
    
    func refreshIfNeeded(from url: URL) async {
        guard shouldRefresh() else { return }
        await refresh(from: url)
    }
    
    func refresh(from url: URL) async {
        guard !isLoading else { return } // prevent two requests from running at once
        
        isLoading = true
        lastError = nil
        
        defer { isLoading = false }
        
        do {
            let loadedFeed = try await loader.load(from: url)
            try Task.checkCancellation()
            
            let checkedAt = now()
            feed = loadedFeed
            lastSuccessfulCheck = checkedAt
            
            let snapshot = NewsFeedSnapshot(
                items: loadedFeed.items,
                exportTimestamp: loadedFeed.meta.timestamp,
                totalRecords: loadedFeed.meta.totalRecords,
                lastSuccessfulCheck: checkedAt
            )
            
            if let snapshotStore {
                lastSaveError = nil
                
                do {
                    try await snapshotStore.save(snapshot)
                } catch {
                    lastSaveError = error
                }
            }
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            lastError = error
        }
    }
}
