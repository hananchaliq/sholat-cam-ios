import SwiftUI

enum AppThemeID: String, CaseIterable, Identifiable, Codable, Sendable {
    case emeraldSanctuary = "emerald-sanctuary"
    case nocturneGold = "nocturne-gold"
    case porcelainCobalt = "porcelain-cobalt"
    case obsidianBronze = "obsidian-bronze"
    case stoneTeal = "stone-teal"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .emeraldSanctuary: return "Emerald Sanctuary"
        case .nocturneGold: return "Nocturne Gold"
        case .porcelainCobalt: return "Porcelain Cobalt"
        case .obsidianBronze: return "Obsidian Bronze"
        case .stoneTeal: return "Stone Teal"
        }
    }

    var subtitle: String {
        switch self {
        case .emeraldSanctuary: return "60% Deep Pine · 30% Forest Glass · 10% Satin Gold"
        case .nocturneGold: return "60% Navy · 30% Slate · 10% Brass Gold"
        case .porcelainCobalt: return "60% Porcelain · 30% White · 10% Cobalt"
        case .obsidianBronze: return "60% Obsidian · 30% Zinc · 10% Champagne"
        case .stoneTeal: return "60% Stone · 30% White · 10% Deep Teal"
        }
    }

    var isDark: Bool {
        switch self {
        case .emeraldSanctuary, .nocturneGold, .obsidianBronze: return true
        case .porcelainCobalt, .stoneTeal: return false
        }
    }

    var colorScheme: ColorScheme {
        isDark ? .dark : .light
    }

    var palette: ThemePalette {
        switch self {
        case .emeraldSanctuary:
            return ThemePalette(
                base60: Color(hex: 0x061616),
                surface30: Color(hex: 0x0D2524),
                elevated: Color(hex: 0x143432),
                accent10: Color(hex: 0xE5B964),
                accentForeground: Color(hex: 0x130E04),
                accentSoft: Color(hex: 0xE5B964).opacity(0.16),
                textPrimary: Color(hex: 0xF2F9F7),
                textSecondary: Color(hex: 0xBED8D3),
                textMuted: Color(hex: 0x7DA19A),
                borderSubtle: Color(hex: 0xD6F0EA).opacity(0.10),
                borderStrong: Color(hex: 0xD6F0EA).opacity(0.20),
                separator: Color(hex: 0xD6F0EA).opacity(0.085),
                fill: Color(hex: 0xE6F4F1).opacity(0.065),
                success: Color(hex: 0x34D399),
                successSoft: Color(hex: 0x34D399).opacity(0.15),
                successForeground: Color(hex: 0x03150E),
                danger: Color(hex: 0xF87171),
                dangerSoft: Color(hex: 0xEF4444).opacity(0.16),
                warning: Color(hex: 0xFBBF24),
                heroStart: Color(hex: 0x103230),
                heroEnd: Color(hex: 0x061414),
                heroBorder: Color(hex: 0xE5B964).opacity(0.30),
                isDark: true
            )
        case .nocturneGold:
            return ThemePalette(
                base60: Color(hex: 0x0B101B),
                surface30: Color(hex: 0x141C2E),
                elevated: Color(hex: 0x1C2740),
                accent10: Color(hex: 0xE0B05C),
                accentForeground: Color(hex: 0x120D04),
                accentSoft: Color(hex: 0xE0B05C).opacity(0.16),
                textPrimary: Color(hex: 0xF4F7FB),
                textSecondary: Color(hex: 0xBCC8DC),
                textMuted: Color(hex: 0x8697B2),
                borderSubtle: Color.white.opacity(0.09),
                borderStrong: Color.white.opacity(0.18),
                separator: Color.white.opacity(0.08),
                fill: Color.white.opacity(0.06),
                success: Color(hex: 0x34D399),
                successSoft: Color(hex: 0x34D399).opacity(0.15),
                successForeground: Color(hex: 0x03150E),
                danger: Color(hex: 0xF87171),
                dangerSoft: Color(hex: 0xEF4444).opacity(0.16),
                warning: Color(hex: 0xFBBF24),
                heroStart: Color(hex: 0x162238),
                heroEnd: Color(hex: 0x0D1321),
                heroBorder: Color(hex: 0xE0B05C).opacity(0.28),
                isDark: true
            )
        case .porcelainCobalt:
            return ThemePalette(
                base60: Color(hex: 0xF3F6FA),
                surface30: Color(hex: 0xFFFFFF),
                elevated: Color(hex: 0xE6ECF5),
                accent10: Color(hex: 0x1D4ED8),
                accentForeground: Color.white,
                accentSoft: Color(hex: 0x1D4ED8).opacity(0.10),
                textPrimary: Color(hex: 0x0F172A),
                textSecondary: Color(hex: 0x334155),
                textMuted: Color(hex: 0x4E5E73),
                borderSubtle: Color(hex: 0x0F172A).opacity(0.08),
                borderStrong: Color(hex: 0x0F172A).opacity(0.16),
                separator: Color(hex: 0x0F172A).opacity(0.075),
                fill: Color(hex: 0x0F172A).opacity(0.05),
                success: Color(hex: 0x047857),
                successSoft: Color(hex: 0x047857).opacity(0.11),
                successForeground: Color.white,
                danger: Color(hex: 0xB91C1C),
                dangerSoft: Color(hex: 0xB91C1C).opacity(0.10),
                warning: Color(hex: 0xB45309),
                heroStart: Color(hex: 0x0F172A),
                heroEnd: Color(hex: 0x172554),
                heroBorder: Color(hex: 0x1D4ED8).opacity(0.32),
                isDark: false
            )
        case .obsidianBronze:
            return ThemePalette(
                base60: Color(hex: 0x09090B),
                surface30: Color(hex: 0x141418),
                elevated: Color(hex: 0x1E1E24),
                accent10: Color(hex: 0xEAB308),
                accentForeground: Color(hex: 0x09090B),
                accentSoft: Color(hex: 0xEAB308).opacity(0.15),
                textPrimary: Color(hex: 0xFAFAFA),
                textSecondary: Color(hex: 0xD4D4D8),
                textMuted: Color(hex: 0x90909D),
                borderSubtle: Color.white.opacity(0.09),
                borderStrong: Color.white.opacity(0.18),
                separator: Color.white.opacity(0.08),
                fill: Color.white.opacity(0.06),
                success: Color(hex: 0x34D399),
                successSoft: Color(hex: 0x34D399).opacity(0.15),
                successForeground: Color(hex: 0x03150E),
                danger: Color(hex: 0xF87171),
                dangerSoft: Color(hex: 0xEF4444).opacity(0.16),
                warning: Color(hex: 0xFBBF24),
                heroStart: Color(hex: 0x1B1915),
                heroEnd: Color(hex: 0x0C0C0E),
                heroBorder: Color(hex: 0xEAB308).opacity(0.28),
                isDark: true
            )
        case .stoneTeal:
            return ThemePalette(
                base60: Color(hex: 0xF1F4F5),
                surface30: Color(hex: 0xFFFFFF),
                elevated: Color(hex: 0xE3E9EB),
                accent10: Color(hex: 0x0F766E),
                accentForeground: Color.white,
                accentSoft: Color(hex: 0x0F766E).opacity(0.11),
                textPrimary: Color(hex: 0x0F1A1D),
                textSecondary: Color(hex: 0x34484D),
                textMuted: Color(hex: 0x475C61),
                borderSubtle: Color(hex: 0x0F171A).opacity(0.085),
                borderStrong: Color(hex: 0x0F171A).opacity(0.16),
                separator: Color(hex: 0x0F171A).opacity(0.08),
                fill: Color(hex: 0x0F171A).opacity(0.05),
                success: Color(hex: 0x0F766E),
                successSoft: Color(hex: 0x0F766E).opacity(0.11),
                successForeground: Color.white,
                danger: Color(hex: 0xB91C1C),
                dangerSoft: Color(hex: 0xB91C1C).opacity(0.10),
                warning: Color(hex: 0xB45309),
                heroStart: Color(hex: 0x102A2E),
                heroEnd: Color(hex: 0x0D1F23),
                heroBorder: Color(hex: 0x0F766E).opacity(0.32),
                isDark: false
            )
        }
    }
}

struct ThemePalette {
    let base60: Color
    let surface30: Color
    let elevated: Color
    let accent10: Color
    let accentForeground: Color
    let accentSoft: Color
    let textPrimary: Color
    let textSecondary: Color
    let textMuted: Color
    let borderSubtle: Color
    let borderStrong: Color
    let separator: Color
    let fill: Color
    let success: Color
    let successSoft: Color
    let successForeground: Color
    let danger: Color
    let dangerSoft: Color
    let warning: Color
    let heroStart: Color
    let heroEnd: Color
    let heroBorder: Color
    let isDark: Bool

    var heroGradient: LinearGradient {
        LinearGradient(
            colors: [heroStart, heroEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

enum SkyPhase: String, Sendable {
    case subuh
    case dhuha
    case dzuhur
    case ashar
    case maghrib
    case isya

    var label: String {
        switch self {
        case .subuh: return "Fajar Subuh"
        case .dhuha: return "Pagi Dhuha"
        case .dzuhur: return "Siang Dzuhur"
        case .ashar: return "Sore Ashar"
        case .maghrib: return "Senja Maghrib"
        case .isya: return "Malam Isya"
        }
    }

    var subtitle: String {
        switch self {
        case .subuh: return "Langit fajar tenang"
        case .dhuha: return "Cahaya pagi cerah"
        case .dzuhur: return "Puncak matahari"
        case .ashar: return "Cahaya sore hangat"
        case .maghrib: return "Ufuk tembaga senja"
        case .isya: return "Keheningan malam"
        }
    }

    var arcColor: Color {
        switch self {
        case .subuh: return Color(hex: 0x8BB8FF)
        case .dhuha: return Color(hex: 0xF2C97D)
        case .dzuhur: return Color(hex: 0x7CE0CC)
        case .ashar: return Color(hex: 0xE5B964)
        case .maghrib: return Color(hex: 0xE59572)
        case .isya: return Color(hex: 0xE5B964)
        }
    }

    var tintColor: Color {
        switch self {
        case .subuh: return Color(hex: 0x6394E0).opacity(0.24)
        case .dhuha: return Color(hex: 0xEBC472).opacity(0.20)
        case .dzuhur: return Color(hex: 0x7DD3C0).opacity(0.18)
        case .ashar: return Color(hex: 0xE5B964).opacity(0.22)
        case .maghrib: return Color(hex: 0xD97757).opacity(0.24)
        case .isya: return Color(hex: 0xE5B964).opacity(0.16)
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
