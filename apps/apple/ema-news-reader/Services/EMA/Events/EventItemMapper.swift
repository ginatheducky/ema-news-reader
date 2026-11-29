//
//  EventItemMapper.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation

enum EventItemMapper {
    static func map(_ record: EventRecord) -> EventItem? {
        guard let url = EMARecordParsing.httpsURL(from: record.eventURL) else {
            return nil
        }
        
        // live broadcast
        guard let liveBroadcast = EMARecordParsing.parseYesNo(record.liveBroadcast) else {
            return nil
        }
        
        // is online
        guard let online = EMARecordParsing.parseYesNo(record.online) else {
            return nil
        }
        
        // date formatter
        let formatter = EMARecordParsing.makeDateFormatter()
        
        guard let publishedDate = EMARecordParsing.parseDate(record.firstPublishedDate, using: formatter) else {
            return nil
        }
        
        let scheduleText = record.dateStartEndDates
        
        return EventItem(
            title: record.title,
            dateStartEndDates: scheduleText,
            liveBroadcast: liveBroadcast,
            online: online,
            location: record.location.isEmpty ? nil : record.location,
            firstPublishedDate: publishedDate,
            lastUpdatedDate: EMARecordParsing.parseDate(record.lastUpdatedDate, using: formatter),
            eventURL: url
        )
    }
}
