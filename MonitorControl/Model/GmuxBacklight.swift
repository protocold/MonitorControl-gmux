//  Copyright © MonitorControl. @JoniVR, @theOneyouseek, @waydabber and others

import Foundation
import IOKit
import os.log

final class GmuxBacklight {
  static let shared = GmuxBacklight()

  private static let serviceName = "GmuxBrightness"
  private static let getSelector: UInt32 = 0
  private static let setSelector: UInt32 = 1
  private static let defaultPerceptualExponent = 3.0
  private static let defaultMinimumRawValue: UInt64 = 2000

  private let queue = DispatchQueue(label: "GmuxBacklight")
  private let persistenceQueue = DispatchQueue(label: "GmuxBacklightPersistence")
  private var pendingPersistence: DispatchWorkItem?
  private var connection: io_connect_t = 0
  private var cachedMaxBrightness: UInt64 = 0
  private var loggedUnavailableService = false

  private init() {}

  private var perceptualExponent: Double {
    if let configured = UserDefaults.standard.object(forKey: "gmuxPerceptualExponent") as? NSNumber, configured.doubleValue >= 1 {
      return configured.doubleValue
    }
    return Self.defaultPerceptualExponent
  }

  private var minimumRawValue: UInt64 {
    if let configured = UserDefaults.standard.object(forKey: "gmuxMinimumRawValue") as? NSNumber {
      return configured.uint64Value
    }
    return Self.defaultMinimumRawValue
  }

  private var persistencePath: String {
    UserDefaults.standard.string(forKey: "gmuxPersistencePath") ?? "/usr/local/hd3000/brightness-level"
  }

  private func persistHardwareValueEventually(_ value: UInt64) {
    self.persistenceQueue.async {
      self.pendingPersistence?.cancel()
      let path = self.persistencePath
      let item = DispatchWorkItem {
        try? (String(value) + "\n").write(toFile: path, atomically: false, encoding: .utf8)
      }
      self.pendingPersistence = item
      self.persistenceQueue.asyncAfter(deadline: .now() + 0.75, execute: item)
    }
  }

  private func openConnectionLocked() {
    let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching(Self.serviceName))
    guard service != 0 else {
      if !self.loggedUnavailableService {
        os_log("GmuxBrightness service is unavailable; falling back to DisplayServices.", type: .info)
        self.loggedUnavailableService = true
      }
      return
    }
    defer {
      IOObjectRelease(service)
    }
    let result = IOServiceOpen(service, mach_task_self_, 0, &self.connection)
    if result != KERN_SUCCESS {
      self.connection = 0
      if !self.loggedUnavailableService {
        os_log("Unable to open GmuxBrightness service: %{public}@", type: .error, String(result))
        self.loggedUnavailableService = true
      }
    }
  }

  private func closeConnectionLocked() {
    if self.connection != 0 {
      IOServiceClose(self.connection)
      self.connection = 0
    }
  }

  private func openIfNeededLocked() -> Bool {
    if self.connection == 0 {
      self.openConnectionLocked()
    }
    return self.connection != 0
  }

  private func readRawBrightnessLocked() -> (brightness: UInt64, maxBrightness: UInt64)? {
    var output = [UInt64](repeating: 0, count: 2)
    var outputCount = UInt32(output.count)
    let result = IOConnectCallScalarMethod(self.connection, Self.getSelector, nil, 0, &output, &outputCount)
    guard result == KERN_SUCCESS, outputCount >= 2, output[1] > 0 else {
      return nil
    }
    self.cachedMaxBrightness = output[1]
    return (output[0], output[1])
  }

  private func writeRawBrightnessLocked(_ value: UInt64) -> Bool {
    var input = [value]
    let result = input.withUnsafeBufferPointer { buffer in
      IOConnectCallScalarMethod(self.connection, Self.setSelector, buffer.baseAddress, UInt32(buffer.count), nil, nil)
    }
    return result == KERN_SUCCESS
  }

  func isServiceAvailable() -> Bool {
    self.queue.sync {
      self.openIfNeededLocked()
    }
  }

  func readRawBrightness() -> (brightness: UInt64, maxBrightness: UInt64)? {
    self.queue.sync {
      guard self.openIfNeededLocked(), let brightness = self.readRawBrightnessLocked() else {
        self.closeConnectionLocked()
        self.cachedMaxBrightness = 0
        return nil
      }
      return brightness
    }
  }

  @discardableResult
  func writeRawBrightness(_ value: UInt64) -> Bool {
    self.queue.sync {
      guard self.openIfNeededLocked(), self.writeRawBrightnessLocked(value) else {
        self.closeConnectionLocked()
        self.cachedMaxBrightness = 0
        return false
      }
      return true
    }
  }

  func readNormalizedBrightness() -> Float? {
    guard let raw = self.readRawBrightness() else {
      return nil
    }
    let linear = min(max(Double(raw.brightness) / Double(raw.maxBrightness), 0), 1)
    return Float(pow(linear, 1 / self.perceptualExponent))
  }

  @discardableResult
  func writeNormalizedBrightness(_ value: Float) -> Bool {
    self.queue.sync {
      guard self.openIfNeededLocked() else {
        return false
      }
      var maxBrightness = self.cachedMaxBrightness
      if maxBrightness == 0 {
        guard let raw = self.readRawBrightnessLocked() else {
          self.closeConnectionLocked()
          return false
        }
        maxBrightness = raw.maxBrightness
      }
      let normalized = min(max(Double(value), 0), 1)
      let linear = pow(normalized, self.perceptualExponent)
      var hardwareValue = UInt64((Double(maxBrightness) * linear).rounded())
      let minimumHardwareValue = min(self.minimumRawValue, maxBrightness)
      hardwareValue = max(hardwareValue, minimumHardwareValue)
      guard self.writeRawBrightnessLocked(hardwareValue) else {
        self.closeConnectionLocked()
        self.cachedMaxBrightness = 0
        return false
      }
      self.persistHardwareValueEventually(hardwareValue)
      return true
    }
  }
}
