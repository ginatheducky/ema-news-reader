//
//  GuidelineItemMapper.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation

enum GuidelineItemMapper {
    static func map(_ record: GuidelineRecord) -> GuidelineItem? {
        guard let url = EMARecordParsing.httpsURL(from: record.guidelineURL) else {
            return nil
        }
        
        // date formatter
        let formatter = EMARecordParsing.makeDateFormatter()
        
        guard let publishedDate = EMARecordParsing.parseDate(record.firstPublishedDate, using: formatter) else {
            return nil
        }
        
        return GuidelineItem(
            title: record.title,
            category: EMARecordParsing.splitList(record.category),
            firstPublishedDate: publishedDate,
            lastUpdatedDate: EMARecordParsing.parseDate(record.lastUpdatedDate, using: formatter),
            guidelineURL: url
        )
    }
}
