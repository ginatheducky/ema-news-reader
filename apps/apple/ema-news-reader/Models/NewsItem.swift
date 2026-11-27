//
//  NewsItem.swift
//  ema-news-reader
//
//  Created by christina on 09.11.26.
//

import Foundation

nonisolated struct NewsItem: Codable, Sendable {
    let title: String
    let pressRelease: Bool
    let relatedMedicineReferral: [String]
    let categories: [String]
    let topics: [String]
    let newsSummary: String?
    let firstPublishedDate: Date
    let lastUpdatedDate: Date?
    let newsURL: URL
    
    func matchesSearch(_ query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmed.isEmpty {
            return true
        }
        
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let titleMatches = title.range(of: trimmed, options: options) != nil
        let summaryMatches = newsSummary?.range(of: trimmed, options: options) != nil
        
        return titleMatches || summaryMatches
    }
    
    func matchesAnyCategory(_ selectedCategories: Set<String>) -> Bool {
        if selectedCategories.isEmpty {
            return true
        }
        
        return categories.contains { category in
            selectedCategories.contains(category)
        }
    }
    
    func matchesAllCategories(_ selectedCategories: Set<String>) -> Bool {        
        return selectedCategories.isSubset(of: Set(categories))
    }
    
    func matchesAnyTopic(_ selectedTopics: Set<String>) -> Bool {
        if selectedTopics.isEmpty {
            return true
        }
        
        return topics.contains { topic in
            selectedTopics.contains(topic)
        }
    }
    
    func matchesAllTopics(_ selectedTopics: Set<String>) -> Bool {
        return selectedTopics.isSubset(of: Set(topics))
    }
}

