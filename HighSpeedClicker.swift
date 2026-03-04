import Foundation
import CoreGraphics
import AppKit

// ===== 設定 =====
let intervalMicros: useconds_t = 4000   // 4ms（2000〜10000あたりで調整）
let clickButton: CGMouseButton = .left
// =================

var running = false
var workerThread: Thread?

func startClicking() {
    if running { return }
    running = true

    // 連打時のカーソル座標（毎回取得して追従）
    // ここでは初期化のみ。実際のクリック座標はループ内で最新値を使う。
    let point = NSEvent.mouseLocation

    guard let src = CGEventSource(stateID: .hidSystemState) else {
        fputs("CGEventSource 取得失敗\n", stderr)
        return
    }

    workerThread = Thread {
        while running {
            let current = NSEvent.mouseLocation
            if let md = CGEvent(
                mouseEventSource: src,
                mouseType: .leftMouseDown,
                mouseCursorPosition: current,
                mouseButton: clickButton
            ), let mu = CGEvent(
                mouseEventSource: src,
                mouseType: .leftMouseUp,
                mouseCursorPosition: current,
                mouseButton: clickButton
            ) {
                md.post(tap: .cghidEventTap)
                mu.post(tap: .cghidEventTap)
            } else {
                fputs("CGEvent 再作成失敗\n", stderr)
            }
            usleep(intervalMicros)
        }
    }
    workerThread?.qualityOfService = .userInteractive
    workerThread?.start()

    print("▶️ 連打開始")
}

func stopClicking() {
    if !running { return }
    running = false
    workerThread = nil
    print("⏹ 連打停止")
}

// ===== グローバルキー監視（1で開始 / 2で停止） =====
let eventMask = CGEventMask(1 << CGEventType.keyDown.rawValue)

guard let eventTap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .headInsertEventTap,
    options: .defaultTap,
    eventsOfInterest: eventMask,
    callback: { _, type, event, _ in
        guard type == .keyDown else { return Unmanaged.passUnretained(event) }
        let keycode = event.getIntegerValueField(.keyboardEventKeycode)
        switch keycode {
        case 18: // 1キー
            startClicking()
        case 19: // 2キー
            stopClicking()
        default:
            break
        }
        return Unmanaged.passUnretained(event)
    },
    userInfo: nil
) else {
    fatalError("イベントタップ作成に失敗（権限不足の可能性）")
}

let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)!
CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: eventTap, enable: true)

print("⌨️ 1キーで開始 / 2キーで停止（Ctrl+Cで終了）")
CFRunLoopRun()
