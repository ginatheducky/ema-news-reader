//
//  EMARecordParsing.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation

/// Shared parsing rules for values in EMA feed records.
///
/// The News, Events, and Guidelines mappers use these rules when
/// converting decoded records into app models.

enum EMARecordParsing {
    
    /// Parses a source link as an absolute HTTPS URL with a nonempty host.
    ///
    /// - Parameter value: The URL string supplied by the EMA feed.
    /// - Returns: The parsed URL, or `nil` if the value fails validation.
    static func httpsURL(from value: String) -> URL? {
        guard let url = URL(string: value),
              url.scheme?.lowercased() == "https",
              let host = url.host,
              !host.isEmpty else {
            return nil
        }
        
        return url
    }
    
    static func parseDate(_ value: String, using formatter: DateFormatter) -> Date? {
        guard let date = formatter.date(from: value),
              formatter.string(from: date) == value else {
            return nil
        }
        return date
    }
    
    static func splitList(_ value: String) -> [String] {
        value.split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
    
    static func makeDateFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "dd/MM/yyyy"
        
        return formatter
    }
    
    static func parseYesNo(_ value: String) -> Bool? {
        switch value {
        case "Yes": return true
        case "No": return false
        default: return nil
        }
    }
}
