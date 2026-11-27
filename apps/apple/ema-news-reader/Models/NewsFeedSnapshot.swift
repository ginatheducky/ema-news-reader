//
//  NewsFeedSnapshot.swift
//  ema-news-reader
//
//  Created by christina on 15.11.26.
//

import Foundation

nonisolated struct NewsFeedSnapshot: Codable, Sendable {
    var schemaVersion: Int = 1
    var items: [NewsItem]
    let exportTimestamp: String // EMA export timestamp from LoadedNewsFeed.meta
    let totalRecords: Int // EMA export number of records
    var lastSuccessfulCheck: Date // the date when the app successfully checked the feed
}

