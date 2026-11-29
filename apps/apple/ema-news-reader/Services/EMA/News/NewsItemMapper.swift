//
//  NewsItemMapper.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation

enum NewsItemMapper {
    static func map(_ record: NewsRecord) -> NewsItem? {
        guard let url = EMARecordParsing.httpsURL(from: record.newsURL) else {
            return nil
        }
        
        // press release
        let pressRelease: Bool
        switch record.pressRelease {
        case "Yes": pressRelease = true
        case "No": pressRelease = false
        default: return nil
        }
        
        // date formatter from EMARecordParsing
        let formatter = EMARecordParsing.makeDateFormatter()
        
        guard let publishedDate = EMARecordParsing.parseDate(record.firstPublishedDate, using: formatter) else {
            return nil
        }
        
        return NewsItem(
            title: record.title,
            pressRelease: pressRelease,
            relatedMedicineReferral: EMARecordParsing.splitList(record.relatedMedicineReferral),
            categories: EMARecordParsing.splitList(record.categories),
            topics: EMARecordParsing.splitList(record.topics),
            newsSummary: record.newsSummary.isEmpty ? nil : record.newsSummary,
            firstPublishedDate: publishedDate,
            lastUpdatedDate: EMARecordParsing.parseDate(record.lastUpdatedDate, using: formatter),
            newsURL: url
        )
    }
}
