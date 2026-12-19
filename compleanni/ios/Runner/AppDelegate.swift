import EventKit
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CalendarPlugin") {
      CalendarPlugin.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NotificationPlugin") {
      NotificationPlugin.register(with: registrar)
    }
  }
}

/// Collega l'app al Calendario Apple tramite EventKit.
///
/// Crea eventi "tutto il giorno" con ricorrenza annuale e, facoltativamente,
/// un promemoria. Gli identificativi degli eventi su iOS sono stringhe.
final class CalendarPlugin: NSObject, FlutterPlugin {
  private let eventStore = EKEventStore()

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.khalifa.compleanni/calendar",
      binaryMessenger: registrar.messenger()
    )
    let instance = CalendarPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "hasPermission":
      result(hasCalendarPermission())
    case "requestPermission":
      requestPermission(result)
    case "listCalendars":
      listCalendars(result)
    case "addBirthday":
      addBirthday(call, result: result)
    case "deleteEvent":
      deleteEvent(call, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func hasCalendarPermission() -> Bool {
    let status = EKEventStore.authorizationStatus(for: .event)
    if #available(iOS 17.0, *) {
      return status == .fullAccess
    }
    return status == .authorized
  }

  private func requestPermission(_ result: @escaping FlutterResult) {
    let status = EKEventStore.authorizationStatus(for: .event)

    if hasCalendarPermission() {
      result(true)
      return
    }

    if status == .denied || status == .restricted {
      result(false)
      return
    }

    if #available(iOS 17.0, *) {
      eventStore.requestFullAccessToEvents { granted, error in
        DispatchQueue.main.async {
          result(granted && error == nil)
        }
      }
    } else {
      eventStore.requestAccess(to: .event) { granted, error in
        DispatchQueue.main.async {
          result(granted && error == nil)
        }
      }
    }
  }

  private func listCalendars(_ result: @escaping FlutterResult) {
    guard hasCalendarPermission() else {
      result(
        FlutterError(
          code: "permesso_calendario",
          message: "Serve l'accesso al calendario per cercare i calendari del telefono.",
          details: nil
        )
      )
      return
    }

    let defaultId = eventStore.defaultCalendarForNewEvents?.calendarIdentifier
    var calendars: [[String: Any]] = []

    for calendar in eventStore.calendars(for: .event) where calendar.allowsContentModifications {
      calendars.append([
        "id": calendar.calendarIdentifier,
        "name": calendar.title,
        "account": calendar.source.title,
        "color": colorInt(calendar.cgColor),
        "isPrimary": calendar.calendarIdentifier == defaultId,
      ])
    }

    calendars.sort { primo, secondo in
      let primoPrimario = primo["isPrimary"] as? Bool ?? false
      let secondPrimario = secondo["isPrimary"] as? Bool ?? false
      if primoPrimario != secondPrimario {
        return primoPrimario
      }
      let primoNome = (primo["name"] as? String ?? "").lowercased()
      let secondoNome = (secondo["name"] as? String ?? "").lowercased()
      return primoNome < secondoNome
    }

    result(calendars)
  }

  private func addBirthday(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard hasCalendarPermission() else {
      result(
        FlutterError(
          code: "permesso_calendario",
          message: "Serve l'accesso al calendario per creare il promemoria.",
          details: nil
        )
      )
      return
    }

    guard let args = call.arguments as? [String: Any] else {
      result(FlutterError(code: "dati_non_validi", message: "Dati mancanti.", details: nil))
      return
    }

    let name = (args["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let month = intValue(args["month"]) ?? 0
    let day = intValue(args["day"]) ?? 0
    let birthYear = intValue(args["year"])
    let note = (args["note"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let reminderMinutes = intValue(args["reminderMinutes"]) ?? 0
    let requestedCalendarId = args["calendarId"] as? String

    guard !name.isEmpty else {
      result(
        FlutterError(
          code: "dati_non_validi",
          message: "Il nome del compleanno è vuoto.",
          details: nil
        )
      )
      return
    }
    guard (1...12).contains(month), (1...31).contains(day) else {
      result(
        FlutterError(
          code: "dati_non_validi",
          message: "La data del compleanno non è valida.",
          details: nil
        )
      )
      return
    }

    let writableCalendars = eventStore.calendars(for: .event)
      .filter { $0.allowsContentModifications }
    let selectedCalendar = writableCalendars.first {
      $0.calendarIdentifier == requestedCalendarId
    } ?? eventStore.defaultCalendarForNewEvents ?? writableCalendars.first

    guard let calendar = selectedCalendar else {
      result(
        FlutterError(
          code: "nessun_calendario",
          message: "Nessun calendario scrivibile trovato. Aggiungi un account iCloud o un calendario locale.",
          details: nil
        )
      )
      return
    }

    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = TimeZone.current
    let today = gregorian.startOfDay(for: Date())
    var eventYear = gregorian.component(.year, from: today)

    guard var startDate = dateFor(
      year: eventYear,
      month: month,
      day: day,
      calendar: gregorian
    ) else {
      result(
        FlutterError(
          code: "data_non_valida",
          message: "Impossibile calcolare la data del compleanno.",
          details: nil
        )
      )
      return
    }

    if startDate < today {
      eventYear += 1
      guard let nextDate = dateFor(
        year: eventYear,
        month: month,
        day: day,
        calendar: gregorian
      ) else {
        result(
          FlutterError(
            code: "data_non_valida",
            message: "Impossibile calcolare la prossima data del compleanno.",
            details: nil
          )
        )
        return
      }
      startDate = nextDate
    }

    guard let endDate = gregorian.date(byAdding: .day, value: 1, to: startDate) else {
      result(
        FlutterError(
          code: "data_non_valida",
          message: "Impossibile calcolare la fine dell'evento.",
          details: nil
        )
      )
      return
    }

    let event = EKEvent(eventStore: eventStore)
    event.calendar = calendar
    event.title = "Compleanno di \(name)"
    event.startDate = startDate
    event.endDate = endDate
    event.isAllDay = true

    var descrizione = "Compleanno di \(name)"
    if let birthYear = birthYear, birthYear > 0 {
      descrizione += "\nAnno di nascita: \(birthYear)"
      descrizione += "\nCompie \(eventYear - birthYear) anni nel \(eventYear)"
    }
    if !note.isEmpty {
      descrizione += "\n\n\(note)"
    }
    descrizione += "\n\nEvento ricorrente ogni anno creato con Compleanni."
    event.notes = descrizione

    if month == 2 && day == 29 {
      // L'ultimo giorno di febbraio esiste sia negli anni bisestili (29)
      // sia in quelli normali (28).
      let regola = EKRecurrenceRule(
        recurrenceWith: .yearly,
        interval: 1,
        daysOfTheWeek: nil,
        daysOfTheMonth: [NSNumber(value: -1)],
        monthsOfTheYear: [NSNumber(value: 2)],
        weeksOfTheYear: nil,
        daysOfTheYear: nil,
        setPositions: nil,
        end: nil
      )
      event.addRecurrenceRule(regola)
    } else {
      event.addRecurrenceRule(
        EKRecurrenceRule(recurrenceWith: .yearly, interval: 1, end: nil)
      )
    }

    if reminderMinutes >= 0 {
      event.addAlarm(
        EKAlarm(relativeOffset: TimeInterval(-reminderMinutes * 60))
      )
    }

    do {
      try eventStore.save(event, span: .thisEvent, commit: true)
      guard let identifier = event.eventIdentifier else {
        result(
          FlutterError(
            code: "creazione_evento",
            message: "Il Calendario Apple non ha restituito l'evento creato.",
            details: nil
          )
        )
        return
      }
      result(identifier)
    } catch {
      result(
        FlutterError(
          code: "creazione_evento",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private func deleteEvent(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard hasCalendarPermission() else {
      result(
        FlutterError(
          code: "permesso_calendario",
          message: "Serve l'accesso al calendario per rimuovere il promemoria.",
          details: nil
        )
      )
      return
    }

    guard
      let args = call.arguments as? [String: Any],
      let eventId = args["eventId"] as? String,
      let event = eventStore.event(withIdentifier: eventId)
    else {
      result(false)
      return
    }

    do {
      try eventStore.remove(event, span: .futureEvents, commit: true)
      result(true)
    } catch {
      result(
        FlutterError(
          code: "eliminazione_evento",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private func dateFor(
    year: Int,
    month: Int,
    day: Int,
    calendar: Calendar
  ) -> Date? {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = 1

    guard
      let firstOfMonth = calendar.date(from: components),
      let days = calendar.range(of: .day, in: .month, for: firstOfMonth)
    else {
      return nil
    }

    components.day = min(day, days.count)
    return calendar.date(from: components)
  }

  private func intValue(_ value: Any?) -> Int? {
    if let number = value as? NSNumber {
      return number.intValue
    }
    if let integer = value as? Int {
      return integer
    }
    return nil
  }

  private func colorInt(_ color: CGColor) -> Int {
    let uiColor = UIColor(cgColor: color)
    var red: CGFloat = 0.91
    var green: CGFloat = 0.36
    var blue: CGFloat = 0.46
    var alpha: CGFloat = 1

    if uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
      let a = Int(alpha * 255) << 24
      let r = Int(red * 255) << 16
      let g = Int(green * 255) << 8
      let b = Int(blue * 255)
      return a | r | g | b
    }
    return 0xFFE85D75
  }
}

/// Notifiche locali annuali per i compleanni.
///
/// Ogni compleanno con notifica attiva ha una notifica ripetuta ogni anno
/// alle 9:00 del giorno scelto, con l'anticipo del promemoria.
final class NotificationPlugin: NSObject, FlutterPlugin {
  private let center = UNUserNotificationCenter.current()

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.khalifa.compleanni/notifications",
      binaryMessenger: registrar.messenger()
    )
    let instance = NotificationPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "hasPermission":
      hasPermission(result)
    case "requestPermission":
      requestPermission(result)
    case "scheduleBirthday":
      scheduleBirthday(call, result: result)
    case "cancelBirthday":
      cancelBirthday(call, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func hasPermission(_ result: @escaping FlutterResult) {
    center.getNotificationSettings { settings in
      let consentito =
        settings.authorizationStatus == .authorized ||
        settings.authorizationStatus == .provisional ||
        settings.authorizationStatus == .ephemeral
      DispatchQueue.main.async {
        result(consentito)
      }
    }
  }

  private func requestPermission(_ result: @escaping FlutterResult) {
    center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
      DispatchQueue.main.async {
        result(granted)
      }
    }
  }

  private func identifier(_ id: String) -> String {
    return "compleanni-\(id)"
  }

  private func scheduleBirthday(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let id = args["id"] as? String
    else {
      result(
        FlutterError(
          code: "dati_non_validi",
          message: "Dati del promemoria mancanti.",
          details: nil
        )
      )
      return
    }

    let name = (args["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let day = intValue(args["day"]) ?? 0
    let month = intValue(args["month"]) ?? 0
    let reminderMinutes = intValue(args["reminderMinutes"]) ?? 0
    let hour = intValue(args["hour"]) ?? 9
    let minute = intValue(args["minute"]) ?? 0
    let notificationId = identifier(id)

    center.removePendingNotificationRequests(withIdentifiers: [notificationId])

    guard reminderMinutes >= 0 else {
      result(true)
      return
    }
    guard
      !name.isEmpty, (1...12).contains(month), (1...31).contains(day),
      (0...23).contains(hour), (0...59).contains(minute)
    else {
      result(
        FlutterError(
          code: "dati_non_validi",
          message: "La data del promemoria non è valida.",
          details: nil
        )
      )
      return
    }

    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = TimeZone.current

    // Anno bisestile di riferimento: anche il 29 febbraio è valido.
    var components = DateComponents()
    components.year = 2024
    components.month = month
    components.day = 1
    guard
      let firstDay = gregorian.date(from: components),
      let daysInMonth = gregorian.range(of: .day, in: .month, for: firstDay)
    else {
      result(false)
      return
    }
    components.day = min(day, daysInMonth.count)
    let daysBefore = reminderMinutes / 1440
    guard
      let birthday = gregorian.date(from: components),
      let reminderDate = gregorian.date(byAdding: .day, value: -daysBefore, to: birthday)
    else {
      result(false)
      return
    }

    let reminderComponentsTmp = gregorian.dateComponents([.month, .day], from: reminderDate)
    var reminderComponents = DateComponents()
    reminderComponents.month = reminderComponentsTmp.month
    reminderComponents.day = reminderComponentsTmp.day
    reminderComponents.hour = hour
    reminderComponents.minute = minute

    let content = UNMutableNotificationContent()
    content.title = "Compleanno di \(name)"
    let days = reminderMinutes / 1440
    if days <= 0 {
      content.body = "Oggi è il suo compleanno! Fagli gli auguri."
    } else if days == 1 {
      content.body = "Domani è il suo compleanno. Preparati a fargli gli auguri!"
    } else {
      content.body = "Mancano \(days) giorni al suo compleanno."
    }
    content.sound = .default

    let trigger = UNCalendarNotificationTrigger(dateMatching: reminderComponents, repeats: true)
    let request = UNNotificationRequest(
      identifier: notificationId,
      content: content,
      trigger: trigger
    )
    center.add(request) { error in
      DispatchQueue.main.async {
        if let error = error {
          result(
            FlutterError(
              code: "programmazione",
              message: error.localizedDescription,
              details: nil
            )
          )
        } else {
          result(true)
        }
      }
    }
  }

  private func cancelBirthday(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let id = args["id"] as? String
    else {
      result(false)
      return
    }
    let notificationId = identifier(id)
    center.removePendingNotificationRequests(withIdentifiers: [notificationId])
    center.removeDeliveredNotifications(withIdentifiers: [notificationId])
    result(true)
  }

  private func intValue(_ value: Any?) -> Int? {
    if let number = value as? NSNumber {
      return number.intValue
    }
    if let integer = value as? Int {
      return integer
    }
    return nil
  }
}
