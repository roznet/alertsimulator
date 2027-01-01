//  MIT License
//
//  Created on 01/01/2025 for alertsimulator
//
//  Copyright (c) 2025 Brice Rosenzweig
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//

import OSLog

import Foundation

func drawRandomElement<T>(elements: [T], probabilities: [Double]) -> T? {
    // Ensure the input arrays have the same size
    guard elements.count == probabilities.count, !elements.isEmpty else {
        print("Error: Elements and probabilities must have the same non-zero length.")
        return nil
    }
    
    // Normalize probabilities if they don't sum to 1
    let totalProbability = probabilities.reduce(0, +)
    let normalizedProbabilities = probabilities.map { $0 / totalProbability }
    
    // Compute cumulative probabilities
    var cumulativeProbabilities: [Double] = []
    var cumulativeSum = 0.0
    for probability in normalizedProbabilities {
        cumulativeSum += probability
        cumulativeProbabilities.append(cumulativeSum)
    }
    
    // Generate a random number between 0 and 1
    let randomValue = Double.random(in: 0...1)
    
    // Find the corresponding element based on the random value
    for (index, cumulativeProbability) in cumulativeProbabilities.enumerated() {
        if randomValue <= cumulativeProbability {
            return elements[index]
        }
    }
    
    return nil // Should never reach here if probabilities are correct
}

struct AlertManager {
    var available : [FlightAlert]
    var aircraft : Aircraft = Aircraft.defaultValue
    var drawnAlerts: [FlightAlert] = []
    
    init(aircraft : Aircraft = Aircraft.defaultValue) {
        self.aircraft = aircraft
        self.available = FlightAlert.availableFor(aircraft: aircraft)
    }
   
    var sampleAlert: FlightAlert {
        let one = FlightAlert(category: .abnormal, action: .simulate, alertType: .situation, message: "No more fuel", uid: -1)
        return one
    }
    
    private func drawKnowledgeQuestion() -> FlightAlert? {
        // Get all available quiz sections
        let sections = aircraft.knowledgeQuestionSections
        guard !sections.isEmpty else { return nil }
        
        // Randomly select a section
        guard let selectedSection = sections.randomElement() else { return nil }
        
        // Get questions from that section
        let questions = aircraft.knowledgeQuestions(for: selectedSection)
        guard !questions.isEmpty else { return nil }
        
        // Up to 3: some sections have fewer, and refusing those made quizzes rarer than asked for
        let selectedQuestions = Array(questions.shuffled().prefix(3))
        
        // Format the submessage with just the questions
        let submessage = selectedQuestions.map { "Q: \($0.question)" }.joined(separator: "\n\n")
        
        return FlightAlert(
            category: .normal,
            action: .review,
            alertType: .situation,
            message: selectedSection + FlightAlert.knowledgeQuestionSuffix,
            uid: FlightAlert.knowledgeQuestionUid,
            submessage: submessage,
            aircraftName: aircraft.aircraftName
        )
    }
    
    func nextAlert(alertParameters : AlertParameters) -> FlightAlert {
        // First decide if we should draw a knowledge question
        let shouldDrawKnowledgeQuestion = Double.random(in: 0...1) < alertParameters.knowledgeQuestionProportion
        
        if shouldDrawKnowledgeQuestion {
            // Try to get a knowledge question with the new sophisticated format
            if let knowledgeAlert = drawKnowledgeQuestion() {
                return knowledgeAlert
            }
        }
        
        // Then the type, so that high priorities among the situations don't crowd out the CAS messages
        return self.drawAlert(alerts: self.candidates(alertParameters: alertParameters), alertParameters: alertParameters)
    }

    /// The CAS messages, or the situations and memory items. An aircraft that has none of one type gets the other.
    private func candidates(alertParameters: AlertParameters) -> [FlightAlert] {
        let drawable = self.available.filter { self.weight($0, alertParameters) > 0 }
        let situations = drawable.filter { $0.level == nil }
        let cas = drawable.filter { $0.level != nil }
        // Its share of all alerts, as a share of those that aren't a quiz
        let notQuiz = 1 - alertParameters.knowledgeQuestionProportion
        let share = notQuiz > 0 ? alertParameters.situationProportion / notQuiz : alertParameters.situationProportion
        let (chosen, other) = Double.random(in: 0..<1) < share ? (situations, cas) : (cas, situations)
        return chosen.isEmpty ? other : chosen
    }

    private func weight(_ alert: FlightAlert, _ parameters: AlertParameters) -> Double {
        switch alert.priority {
        case .high: return parameters.highPriorityMultiplier
        case .medium: return parameters.mediumPriorityMultiplier
        case .low: return parameters.lowPriorityMultiplier
        case .none: return 0
        }
    }
    
    mutating func reset(aircraft : Aircraft? = nil) {
        if let aircraft = aircraft {
            self.aircraft = aircraft
        }
        self.available = FlightAlert.availableFor(aircraft: self.aircraft)
        self.drawnAlerts = []
    }
    
    mutating func drawNextAlert(alertParameters : AlertParameters) -> FlightAlert {
        let next = self.nextAlert(alertParameters: alertParameters)
        
        // Only track regular alerts for repeat prevention
        if !next.isKnowledgeQuestion {
            self.drawnAlerts.append(next)
            self.available.removeAll(where: { $0.uniqueIdentifier == next.uniqueIdentifier })
            
            // Use the configured threshold for alert repeats
            if self.drawnAlerts.count > alertParameters.alertRepeatThreshold {
                let first = self.drawnAlerts.removeFirst()
                self.available.append(first)
            }
        }
        
        return next
    }
    
    func drawAlert(alerts : [FlightAlert], alertParameters : AlertParameters) -> FlightAlert {
        let next = drawRandomElement(elements: alerts, probabilities: alerts.map { self.weight($0, alertParameters) })
        return next ?? self.sampleAlert
    }
}
