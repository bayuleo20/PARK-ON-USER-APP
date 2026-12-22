import CoreNFC
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let cardReader = CardReader()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    cardReader.register(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

/// Pembaca UID kartu lewat NFC iPhone. Hanya UID yang dibaca, isi kartu tidak disentuh.
/// Sisi Dart: lib/device/card_reader.dart. Kejadian yang dikirim sama dengan MainActivity.kt, kecuali status
/// "idle": di iOS pembacaan dimulai dari tombol dan memakai jendela bawaan iOS.
final class CardReader: NSObject, FlutterStreamHandler, NFCTagReaderSessionDelegate {
  private var sink: FlutterEventSink?
  private var session: NFCTagReaderSession?

  func register(messenger: FlutterBinaryMessenger) {
    FlutterEventChannel(name: "id.parkon/nfc/events", binaryMessenger: messenger).setStreamHandler(self)
    FlutterMethodChannel(name: "id.parkon/nfc", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "start" else { return result(FlutterMethodNotImplemented) }
        self?.start()
        result(nil)
      }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    events(["status": NFCTagReaderSession.readingAvailable ? "idle" : "unsupported"])
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    session?.invalidate()
    session = nil
    return nil
  }

  private func start() {
    guard session == nil, NFCTagReaderSession.readingAvailable else { return }
    session = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: .main)
    session?.alertMessage = "Tempelkan kartu Park-On ke bagian atas iPhone."
    session?.begin()
  }

  func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

  /// Selesai, dibatalkan pengguna, atau habis waktu. Tombol di layar siap dipakai lagi.
  func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
    if self.session === session { self.session = nil }
  }

  func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
    guard let tag = tags.first else { return }
    let type: String
    var id: Data
    switch tag {
    case .miFare(let t):
      (type, id) = ("A", t.identifier)
    case .iso15693(let t):
      (type, id) = ("V", t.identifier)
      // UID ISO 15693 selalu diawali E0. Samakan urutannya dengan yang dikirim Android.
      if id.first != 0xE0, id.last == 0xE0 { id = Data(id.reversed()) }
    case .iso7816(let t):
      // Tipe A punya historical bytes, tipe B (mis. e-KTP) punya application data.
      (type, id) = (t.applicationData == nil ? "A" : "B", t.identifier)
    default:
      (type, id) = ("other", Data())
    }
    session.alertMessage = "Kartu terbaca."
    session.invalidate()
    sink?(["uid": id.map { String(format: "%02X", $0) }.joined(), "type": type])
  }
}
