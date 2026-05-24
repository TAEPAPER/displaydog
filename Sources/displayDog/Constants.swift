import AppKit
import Foundation

let INTERVAL_PRESETS: [(label: String, seconds: TimeInterval)] = [
    ("10초", 10),
    ("1분", 60),
    ("10분", 600),
    ("30분", 1800),
    ("1시간", 3600),
    ("2시간", 7200),
]
let DEFAULT_INTERVAL: TimeInterval = 10
let INTERVAL_KEY = "intervalSeconds"
let DOGS_KEY = "dogs.v2"
let SELECTED_KEY = "selectedDog"
let ADOPTING_KEY = "adoptingBreedId"
let ADOPTION_PROGRESS_KEY = "adoptionProgressSeconds"
let DOG_DISPLAY_SIZE: CGFloat = 96
let BASELINE_PADDING: CGFloat = 8

let DOG_NAMES = ["초코", "보리", "콩이", "두부", "뭉치", "구름", "모카", "감자",
                 "토토", "단비", "복실", "별이", "방울", "꼬미", "솜이", "달이",
                 "포포", "쫑이", "댕댕", "쿠키", "라떼", "꿀이", "탱고", "삐삐"]

/// Height of the Dock at the bottom of the main screen. Returns 0 when the
/// Dock is hidden or positioned on the left/right side.
func dockBottomInset() -> CGFloat {
    guard let screen = NSScreen.main else { return 0 }
    return max(0, screen.visibleFrame.minY - screen.frame.minY)
}
