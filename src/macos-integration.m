/*
 * Copyright (C) 2026 GNOME Calculator contributors
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version. See http://www.gnu.org/copyleft/gpl.html the full text of the
 * license.
 */

#import <Cocoa/Cocoa.h>
#include <glib.h>
#include "macos-integration.h"

#ifdef __APPLE__

static MacOSActionCallback g_action_callback = NULL;
static NSString *g_current_mode = @"basic";

// Preference Keys
static NSString * const kTouchBarConfigKey = @"GnomeCalculatorTouchBarCategories";
static NSString * const kTouchBarModesKey  = @"GnomeCalculatorActiveTouchBarModes";

// Identifier Constants
static NSString * const TBItemClear        = @"org.gnome.Calculator.tb.clear";
static NSString * const TBItemUndo         = @"org.gnome.Calculator.tb.undo";
static NSString * const TBItemModes        = @"org.gnome.Calculator.tb.modes";
static NSString * const TBItemBases        = @"org.gnome.Calculator.tb.bases";

// Arithmetic & Basic Operators
static NSString * const TBItemOpAdd        = @"org.gnome.Calculator.tb.op.add";
static NSString * const TBItemOpSub        = @"org.gnome.Calculator.tb.op.sub";
static NSString * const TBItemOpMul        = @"org.gnome.Calculator.tb.op.mul";
static NSString * const TBItemOpDiv        = @"org.gnome.Calculator.tb.op.div";
static NSString * const TBItemOpEqual      = @"org.gnome.Calculator.tb.op.equal";
static NSString * const TBItemOpPercent    = @"org.gnome.Calculator.tb.op.percent";
static NSString * const TBItemOpLParen     = @"org.gnome.Calculator.tb.op.lparen";
static NSString * const TBItemOpRParen     = @"org.gnome.Calculator.tb.op.rparen";

// Advanced Math & Powers
static NSString * const TBItemOpPow        = @"org.gnome.Calculator.tb.op.pow";
static NSString * const TBItemOpSquare     = @"org.gnome.Calculator.tb.op.square";
static NSString * const TBItemOpCube       = @"org.gnome.Calculator.tb.op.cube";
static NSString * const TBItemOpSqrt       = @"org.gnome.Calculator.tb.op.sqrt";
static NSString * const TBItemOpCbrt       = @"org.gnome.Calculator.tb.op.cbrt";
static NSString * const TBItemOpFact       = @"org.gnome.Calculator.tb.op.fact";
static NSString * const TBItemOpAbs        = @"org.gnome.Calculator.tb.op.abs";

// Trigonometry
static NSString * const TBItemFnSin        = @"org.gnome.Calculator.tb.fn.sin";
static NSString * const TBItemFnCos        = @"org.gnome.Calculator.tb.fn.cos";
static NSString * const TBItemFnTan        = @"org.gnome.Calculator.tb.fn.tan";
static NSString * const TBItemFnAsin       = @"org.gnome.Calculator.tb.fn.asin";
static NSString * const TBItemFnAcos       = @"org.gnome.Calculator.tb.fn.acos";
static NSString * const TBItemFnAtan       = @"org.gnome.Calculator.tb.fn.atan";
static NSString * const TBItemFnSinh       = @"org.gnome.Calculator.tb.fn.sinh";
static NSString * const TBItemFnCosh       = @"org.gnome.Calculator.tb.fn.cosh";
static NSString * const TBItemFnTanh       = @"org.gnome.Calculator.tb.fn.tanh";

// Logarithms & Exponential
static NSString * const TBItemFnLn         = @"org.gnome.Calculator.tb.fn.ln";
static NSString * const TBItemFnLog        = @"org.gnome.Calculator.tb.fn.log";
static NSString * const TBItemFnLog2       = @"org.gnome.Calculator.tb.fn.log2";
static NSString * const TBItemFnExp        = @"org.gnome.Calculator.tb.fn.exp";

// Constants
static NSString * const TBItemConstPi      = @"org.gnome.Calculator.tb.const.pi";
static NSString * const TBItemConstE       = @"org.gnome.Calculator.tb.const.e";
static NSString * const TBItemConstI       = @"org.gnome.Calculator.tb.const.i";

// Programming & Bitwise
static NSString * const TBItemProgAnd      = @"org.gnome.Calculator.tb.prog.and";
static NSString * const TBItemProgOr       = @"org.gnome.Calculator.tb.prog.or";
static NSString * const TBItemProgXor      = @"org.gnome.Calculator.tb.prog.xor";
static NSString * const TBItemProgNot      = @"org.gnome.Calculator.tb.prog.not";
static NSString * const TBItemProgShl      = @"org.gnome.Calculator.tb.prog.shl";
static NSString * const TBItemProgShr      = @"org.gnome.Calculator.tb.prog.shr";
static NSString * const TBItemProgMod      = @"org.gnome.Calculator.tb.prog.mod";
static NSString * const TBItemProgHex      = @"org.gnome.Calculator.tb.prog.hex";
static NSString * const TBItemProgDec      = @"org.gnome.Calculator.tb.prog.dec";
static NSString * const TBItemProgOct      = @"org.gnome.Calculator.tb.prog.oct";
static NSString * const TBItemProgBin      = @"org.gnome.Calculator.tb.prog.bin";

// Groups
static NSString * const TBItemGroupOps     = @"org.gnome.Calculator.tb.group.operators";
static NSString * const TBItemGroupSci     = @"org.gnome.Calculator.tb.group.scientific";
static NSString * const TBItemGroupProg    = @"org.gnome.Calculator.tb.group.programming";

// Configuration Categories Keys
static NSString * const kCatBasicOps  = @"basic_ops";
static NSString * const kCatParens    = @"parens_pct";
static NSString * const kCatModes     = @"modes";
static NSString * const kCatPowers    = @"powers_roots";
static NSString * const kCatTrig      = @"trig";
static NSString * const kCatLog       = @"log_exp";
static NSString * const kCatConst     = @"constants";
static NSString * const kCatProgOps   = @"prog_ops";
static NSString * const kCatProgBases = @"prog_bases";

static NSMutableDictionary<NSString *, NSNumber *> *g_categories = nil;
static NSMutableArray<NSString *> *g_active_modes = nil;

// Undo State History
static NSDictionary<NSString *, NSNumber *> *g_undo_categories = nil;
static NSArray<NSString *> *g_undo_modes = nil;

static NSArray<NSString *> *g_touchbar_allowed_identifiers = nil;

static void ensure_allowed_identifiers(void) {
    if (!g_touchbar_allowed_identifiers) {
        g_touchbar_allowed_identifiers = @[
            TBItemClear,
            TBItemUndo,
            TBItemModes,
            TBItemBases,
            TBItemGroupOps,
            TBItemGroupSci,
            TBItemGroupProg,
            TBItemOpAdd,
            TBItemOpSub,
            TBItemOpMul,
            TBItemOpDiv,
            TBItemOpEqual,
            TBItemOpPercent,
            TBItemOpLParen,
            TBItemOpRParen,
            TBItemOpPow,
            TBItemOpSquare,
            TBItemOpCube,
            TBItemOpSqrt,
            TBItemOpCbrt,
            TBItemOpFact,
            TBItemOpAbs,
            TBItemFnSin,
            TBItemFnCos,
            TBItemFnTan,
            TBItemFnAsin,
            TBItemFnAcos,
            TBItemFnAtan,
            TBItemFnSinh,
            TBItemFnCosh,
            TBItemFnTanh,
            TBItemFnLn,
            TBItemFnLog,
            TBItemFnLog2,
            TBItemFnExp,
            TBItemConstPi,
            TBItemConstE,
            TBItemConstI,
            TBItemProgAnd,
            TBItemProgOr,
            TBItemProgXor,
            TBItemProgNot,
            TBItemProgShl,
            TBItemProgShr,
            TBItemProgMod,
            TBItemProgHex,
            TBItemProgDec,
            TBItemProgOct,
            TBItemProgBin,
            NSTouchBarItemIdentifierFlexibleSpace,
            NSTouchBarItemIdentifierFixedSpaceSmall,
            NSTouchBarItemIdentifierFixedSpaceLarge
        ];
    }
}

static void load_categories(void) {
    if (g_categories) return;
    NSDictionary *saved = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kTouchBarConfigKey];
    if (saved) {
        g_categories = [saved mutableCopy];
    } else {
        g_categories = [@{
            kCatBasicOps:  @YES,
            kCatParens:    @YES,
            kCatModes:     @YES,
            kCatPowers:    @NO,
            kCatTrig:      @NO,
            kCatLog:       @NO,
            kCatConst:     @NO,
            kCatProgOps:   @NO,
            kCatProgBases: @NO,
        } mutableCopy];
    }
}

static void save_categories(void) {
    if (g_categories) {
        [[NSUserDefaults standardUserDefaults] setObject:g_categories forKey:kTouchBarConfigKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
}

static void load_active_modes(void) {
    if (g_active_modes) return;
    NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:kTouchBarModesKey];
    if (saved && [saved isKindOfClass:[NSArray class]] && saved.count > 0) {
        g_active_modes = [saved mutableCopy];
    } else {
        // Default: Basic, Adv, Keyboard per user preference
        g_active_modes = [@[@"basic", @"advanced", @"keyboard"] mutableCopy];
    }
}

static void save_active_modes(void) {
    if (g_active_modes) {
        [[NSUserDefaults standardUserDefaults] setObject:g_active_modes forKey:kTouchBarModesKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
}

static void push_undo_state(void) {
    if (g_categories) {
        g_undo_categories = [g_categories copy];
    }
    if (g_active_modes) {
        g_undo_modes = [g_active_modes copy];
    }
}

// Forward declarations
static NSTouchBar *g_touchbar = nil;
static void update_touchbar_items_and_refresh(void);
static NSArray<NSString *> *build_items_for_categories(NSDictionary<NSString *, NSNumber *> *cats);

#pragma mark - Visual Touch Bar Configurator Dialog

@class TouchBarConfigPanel;
static TouchBarConfigPanel *g_config_window = nil;
static NSStackView *g_preview_stack = nil;

@interface TouchBarConfigPanel : NSPanel <NSWindowDelegate>
@end

@implementation TouchBarConfigPanel
- (NSTouchBar *)makeTouchBar {
    return g_touchbar;
}

- (void)close {
    g_config_window = nil;
    g_preview_stack = nil;
    [super close];
}

- (void)windowWillClose:(NSNotification *)notification {
    g_config_window = nil;
    g_preview_stack = nil;
}
@end

@interface TouchBarConfigController : NSObject
+ (void)showConfigWindow;
+ (void)checkboxChanged:(NSButton *)sender;
+ (void)modeCheckboxChanged:(NSButton *)sender;
+ (void)presetChanged:(NSSegmentedControl *)sender;
+ (void)undoClicked:(id)sender;
+ (void)openNativePalette:(id)sender;
+ (void)closeConfigWindow:(id)sender;
+ (void)refreshPreview;
+ (void)updateCheckboxesInWindow;
@end

@implementation TouchBarConfigController

+ (void)showConfigWindow {
    load_categories();
    load_active_modes();
    push_undo_state();

    if (g_config_window && [g_config_window isVisible]) {
        g_config_window.touchBar = g_touchbar;
        [g_config_window makeKeyAndOrderFront:nil];
        return;
    }

    // If an existing closed window pointer remains, clear it
    if (g_config_window) {
        [g_config_window close];
        g_config_window = nil;
        g_preview_stack = nil;
    }

    NSRect frame = NSMakeRect(0, 0, 580, 580);
    g_config_window = [[TouchBarConfigPanel alloc] initWithContentRect:frame
                                                             styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow
                                                               backing:NSBackingStoreBuffered
                                                                 defer:NO];
    [g_config_window setReleasedWhenClosed:NO];
    g_config_window.delegate = g_config_window;
    g_config_window.level = NSFloatingWindowLevel;
    [g_config_window setFloatingPanel:YES];
    [g_config_window setHidesOnDeactivate:NO];
    g_config_window.title = @"Touch Bar anpassen – Rechner";
    [g_config_window center];
    g_config_window.touchBar = g_touchbar;

    NSView *content = g_config_window.contentView;

    // Header
    NSTextField *titleLabel = [NSTextField labelWithString:@"Touch Bar Belegung"];
    titleLabel.frame = NSMakeRect(24, 536, 532, 26);
    titleLabel.font = [NSFont boldSystemFontOfSize:17];
    [content addSubview:titleLabel];

    NSTextField *descLabel = [NSTextField labelWithString:@"Wähle Schnell-Vorlagen oder passe Modi & Funktionsblöcke individuell an:"];
    descLabel.frame = NSMakeRect(24, 514, 532, 18);
    descLabel.font = [NSFont systemFontOfSize:12];
    descLabel.textColor = [NSColor secondaryLabelColor];
    [content addSubview:descLabel];

    // Live Preview Box
    NSBox *previewBox = [[NSBox alloc] initWithFrame:NSMakeRect(20, 428, 540, 78)];
    previewBox.title = @"Live-Vorschau der Touch Bar";
    previewBox.titleFont = [NSFont boldSystemFontOfSize:11];

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(10, 8, 520, 44)];
    scroll.hasHorizontalScroller = YES;
    scroll.hasVerticalScroller = NO;
    scroll.borderType = NSNoBorder;
    scroll.drawsBackground = NO;

    g_preview_stack = [[NSStackView alloc] initWithFrame:NSMakeRect(0, 0, 520, 32)];
    g_preview_stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    g_preview_stack.spacing = 6;
    scroll.documentView = g_preview_stack;
    [previewBox.contentView addSubview:scroll];
    [content addSubview:previewBox];

    // Presets
    NSTextField *presetTitle = [NSTextField labelWithString:@"Schnell-Vorlagen:"];
    presetTitle.frame = NSMakeRect(24, 396, 140, 20);
    presetTitle.font = [NSFont boldSystemFontOfSize:12];
    [content addSubview:presetTitle];

    NSSegmentedControl *presetSeg = [NSSegmentedControl segmentedControlWithLabels:@[@"Standard", @"Wissenschaft", @"Programmierer", @"Alles"]
                                                                      trackingMode:NSSegmentSwitchTrackingMomentary
                                                                            target:self
                                                                            action:@selector(presetChanged:)];
    presetSeg.frame = NSMakeRect(150, 392, 410, 26);
    [content addSubview:presetSeg];

    // Separator 1
    NSBox *sep1 = [[NSBox alloc] initWithFrame:NSMakeRect(20, 378, 540, 1)];
    sep1.boxType = NSBoxSeparator;
    [content addSubview:sep1];

    // Mode Selector Customization Section
    NSButton *modesMainBtn = [NSButton checkboxWithTitle:@"Modus-Wähler in Touch Bar anzeigen" target:self action:@selector(checkboxChanged:)];
    modesMainBtn.frame = NSMakeRect(28, 350, 520, 22);
    modesMainBtn.font = [NSFont boldSystemFontOfSize:12];
    modesMainBtn.identifier = kCatModes;
    modesMainBtn.state = [g_categories[kCatModes] boolValue] ? NSControlStateValueOn : NSControlStateValueOff;
    [content addSubview:modesMainBtn];

    // Mode sub-checkboxes
    NSArray *modeChecks = @[
        @{@"id": @"basic",       @"title": @"Basic",    @"x": @48,  @"w": @75},
        @{@"id": @"advanced",    @"title": @"Adv",      @"x": @125, @"w": @75},
        @{@"id": @"keyboard",    @"title": @"Keyboard", @"x": @200, @"w": @95},
        @{@"id": @"financial",   @"title": @"Fin",      @"x": @298, @"w": @75},
        @{@"id": @"programming", @"title": @"Prog",     @"x": @375, @"w": @75},
        @{@"id": @"conversion",  @"title": @"Conv",     @"x": @452, @"w": @85},
    ];

    for (NSDictionary *mc in modeChecks) {
        NSButton *btn = [NSButton checkboxWithTitle:mc[@"title"] target:self action:@selector(modeCheckboxChanged:)];
        btn.frame = NSMakeRect([mc[@"x"] floatValue], 326, [mc[@"w"] floatValue], 20);
        btn.identifier = mc[@"id"];
        btn.font = [NSFont systemFontOfSize:11];
        btn.state = [g_active_modes containsObject:mc[@"id"]] ? NSControlStateValueOn : NSControlStateValueOff;
        [content addSubview:btn];
    }

    // Separator 2
    NSBox *sep2 = [[NSBox alloc] initWithFrame:NSMakeRect(20, 314, 540, 1)];
    sep2.boxType = NSBoxSeparator;
    [content addSubview:sep2];

    // Operator & Function Block Checkboxes
    NSArray *checks = @[
        @{@"key": kCatBasicOps,  @"title": @"Grundrechenarten (+, −, ×, ÷, =)",                     @"y": @284},
        @{@"key": kCatParens,    @"title": @"Klammern & Prozent ( ( , ) , % )",                     @"y": @256},
        @{@"key": kCatPowers,    @"title": @"Potenzen & Wurzeln (xʸ, x², x³, √, ∛, !, |x|)",        @"y": @228},
        @{@"key": kCatTrig,      @"title": @"Trigonometrie (sin, cos, tan, sin⁻¹, cos⁻¹, tan⁻¹)",   @"y": @200},
        @{@"key": kCatLog,       @"title": @"Logarithmen & Exponential (ln, log, log₂, eˣ)",        @"y": @172},
        @{@"key": kCatConst,     @"title": @"Mathematische Konstanten (π, e, i)",                   @"y": @144},
        @{@"key": kCatProgOps,   @"title": @"Programmierer: Bitwise & Shift (AND, OR, XOR, NOT, «, », MOD)", @"y": @116},
        @{@"key": kCatProgBases, @"title": @"Programmierer: Zahlenbasis-Wähler (HEX, DEC, OCT, BIN)",        @"y": @88},
    ];

    for (NSDictionary *c in checks) {
        NSButton *btn = [NSButton checkboxWithTitle:c[@"title"] target:self action:@selector(checkboxChanged:)];
        btn.frame = NSMakeRect(28, [c[@"y"] floatValue], 520, 22);
        btn.identifier = c[@"key"];
        btn.state = [g_categories[c[@"key"]] boolValue] ? NSControlStateValueOn : NSControlStateValueOff;
        [content addSubview:btn];
    }

    // Separator 3
    NSBox *sep3 = [[NSBox alloc] initWithFrame:NSMakeRect(20, 68, 540, 1)];
    sep3.boxType = NSBoxSeparator;
    [content addSubview:sep3];

    // Bottom Bar
    NSButton *undoBtn = [NSButton buttonWithTitle:@"↩ Widerrufen" target:self action:@selector(undoClicked:)];
    undoBtn.frame = NSMakeRect(20, 18, 120, 34);
    undoBtn.keyEquivalent = @"z";
    undoBtn.keyEquivalentModifierMask = NSEventModifierFlagCommand;
    [content addSubview:undoBtn];

    NSButton *nativeBtn = [NSButton buttonWithTitle:@"macOS Drag & Drop Menü…" target:self action:@selector(openNativePalette:)];
    nativeBtn.frame = NSMakeRect(160, 18, 200, 34);
    [content addSubview:nativeBtn];

    NSButton *doneBtn = [NSButton buttonWithTitle:@"Fertig" target:self action:@selector(closeConfigWindow:)];
    doneBtn.frame = NSMakeRect(460, 18, 100, 34);
    doneBtn.bezelColor = [NSColor systemBlueColor];
    doneBtn.keyEquivalent = @"\r";
    [content addSubview:doneBtn];

    [self refreshPreview];
    [g_config_window makeKeyAndOrderFront:nil];
}

+ (void)refreshPreview {
    if (!g_preview_stack) return;

    for (NSView *v in [g_preview_stack.arrangedSubviews copy]) {
        [g_preview_stack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    // Always Clear and Undo
    NSButton *cBtn = [NSButton buttonWithTitle:@"C" target:nil action:nil];
    cBtn.bezelColor = [NSColor systemRedColor];
    [g_preview_stack addArrangedSubview:cBtn];

    NSButton *uBtn = [NSButton buttonWithTitle:@"⌫" target:nil action:nil];
    [g_preview_stack addArrangedSubview:uBtn];

    if ([g_categories[kCatModes] boolValue]) {
        load_active_modes();
        NSMutableArray *modeLabels = [NSMutableArray array];
        for (NSString *m in g_active_modes) {
            if ([m isEqualToString:@"basic"]) [modeLabels addObject:@"Basic"];
            else if ([m isEqualToString:@"advanced"]) [modeLabels addObject:@"Adv"];
            else if ([m isEqualToString:@"keyboard"]) [modeLabels addObject:@"Keyb"];
            else if ([m isEqualToString:@"financial"]) [modeLabels addObject:@"Fin"];
            else if ([m isEqualToString:@"programming"]) [modeLabels addObject:@"Prog"];
            else if ([m isEqualToString:@"conversion"]) [modeLabels addObject:@"Conv"];
        }
        if (modeLabels.count > 0) {
            NSSegmentedControl *sc = [NSSegmentedControl segmentedControlWithLabels:modeLabels
                                                                       trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                             target:nil action:nil];
            [g_preview_stack addArrangedSubview:sc];
        }
    }

    if ([g_categories[kCatProgBases] boolValue]) {
        NSSegmentedControl *bc = [NSSegmentedControl segmentedControlWithLabels:@[@"HEX", @"DEC", @"BIN"]
                                                                   trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                         target:nil action:nil];
        [g_preview_stack addArrangedSubview:bc];
    }

    if ([g_categories[kCatParens] boolValue]) {
        for (NSString *t in @[@"(", @")", @"%"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
    }

    if ([g_categories[kCatPowers] boolValue]) {
        for (NSString *t in @[@"x²", @"√", @"xʸ", @"!"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
    }

    if ([g_categories[kCatTrig] boolValue]) {
        for (NSString *t in @[@"sin", @"cos", @"tan"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
    }

    if ([g_categories[kCatLog] boolValue]) {
        for (NSString *t in @[@"ln", @"log"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
    }

    if ([g_categories[kCatConst] boolValue]) {
        for (NSString *t in @[@"π", @"e"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
    }

    if ([g_categories[kCatProgOps] boolValue]) {
        for (NSString *t in @[@"AND", @"OR", @"XOR", @"NOT", @"«", @"»"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
    }

    if ([g_categories[kCatBasicOps] boolValue]) {
        for (NSString *t in @[@"÷", @"×", @"−", @"+"]) {
            [g_preview_stack addArrangedSubview:[NSButton buttonWithTitle:t target:nil action:nil]];
        }
        NSButton *eq = [NSButton buttonWithTitle:@"=" target:nil action:nil];
        eq.bezelColor = [NSColor systemOrangeColor];
        [g_preview_stack addArrangedSubview:eq];
    }
}

+ (void)updateCheckboxesInWindow {
    if (!g_config_window) return;
    for (NSView *v in g_config_window.contentView.subviews) {
        if ([v isKindOfClass:[NSButton class]] && v.identifier) {
            NSButton *b = (NSButton *)v;
            if (g_categories[b.identifier]) {
                b.state = [g_categories[b.identifier] boolValue] ? NSControlStateValueOn : NSControlStateValueOff;
            } else if ([@[@"basic", @"advanced", @"keyboard", @"financial", @"programming", @"conversion"] containsObject:b.identifier]) {
                b.state = [g_active_modes containsObject:b.identifier] ? NSControlStateValueOn : NSControlStateValueOff;
            }
        }
    }
}

+ (void)checkboxChanged:(NSButton *)sender {
    NSString *key = sender.identifier;
    if (key && g_categories) {
        push_undo_state();
        g_categories[key] = @(sender.state == NSControlStateValueOn);
        save_categories();
        update_touchbar_items_and_refresh();
        [self refreshPreview];
    }
}

+ (void)modeCheckboxChanged:(NSButton *)sender {
    NSString *m = sender.identifier;
    if (!m) return;
    load_active_modes();
    push_undo_state();

    if (sender.state == NSControlStateValueOn) {
        if (![g_active_modes containsObject:m]) {
            NSArray *order = @[@"basic", @"advanced", @"keyboard", @"financial", @"programming", @"conversion"];
            NSMutableArray *newList = [NSMutableArray array];
            for (NSString *cand in order) {
                if ([g_active_modes containsObject:cand] || [cand isEqualToString:m]) {
                    [newList addObject:cand];
                }
            }
            g_active_modes = newList;
        }
    } else {
        if (g_active_modes.count > 1) {
            [g_active_modes removeObject:m];
        } else {
            // Keep at least one mode active
            sender.state = NSControlStateValueOn;
            return;
        }
    }

    save_active_modes();
    update_touchbar_items_and_refresh();
    [self refreshPreview];
}

+ (void)presetChanged:(NSSegmentedControl *)sender {
    NSInteger sel = sender.selectedSegment;
    load_active_modes();
    push_undo_state();

    if (sel == 0) { // Standard (Basic, Adv, Keyboard)
        g_categories[kCatBasicOps]  = @YES;
        g_categories[kCatParens]    = @YES;
        g_categories[kCatModes]     = @YES;
        g_categories[kCatPowers]    = @NO;
        g_categories[kCatTrig]      = @NO;
        g_categories[kCatLog]       = @NO;
        g_categories[kCatConst]     = @NO;
        g_categories[kCatProgOps]   = @NO;
        g_categories[kCatProgBases] = @NO;
        g_active_modes = [@[@"basic", @"advanced", @"keyboard"] mutableCopy];
    } else if (sel == 1) { // Wissenschaft
        g_categories[kCatBasicOps]  = @YES;
        g_categories[kCatParens]    = @YES;
        g_categories[kCatModes]     = @YES;
        g_categories[kCatPowers]    = @YES;
        g_categories[kCatTrig]      = @YES;
        g_categories[kCatLog]       = @YES;
        g_categories[kCatConst]     = @YES;
        g_categories[kCatProgOps]   = @NO;
        g_categories[kCatProgBases] = @NO;
        g_active_modes = [@[@"basic", @"advanced", @"keyboard"] mutableCopy];
    } else if (sel == 2) { // Programmierer
        g_categories[kCatBasicOps]  = @YES;
        g_categories[kCatParens]    = @YES;
        g_categories[kCatModes]     = @YES;
        g_categories[kCatPowers]    = @NO;
        g_categories[kCatTrig]      = @NO;
        g_categories[kCatLog]       = @NO;
        g_categories[kCatConst]     = @NO;
        g_categories[kCatProgOps]   = @YES;
        g_categories[kCatProgBases] = @YES;
        g_active_modes = [@[@"basic", @"programming"] mutableCopy];
    } else if (sel == 3) { // Alles
        for (NSString *k in [g_categories allKeys]) {
            g_categories[k] = @YES;
        }
        g_active_modes = [@[@"basic", @"advanced", @"keyboard", @"financial", @"programming", @"conversion"] mutableCopy];
    }

    save_categories();
    save_active_modes();
    update_touchbar_items_and_refresh();
    [self updateCheckboxesInWindow];
    [self refreshPreview];
}

+ (void)undoClicked:(id)sender {
    if (g_undo_categories && g_undo_modes) {
        NSDictionary *curCats = [g_categories copy];
        NSArray *curModes = [g_active_modes copy];

        g_categories = [g_undo_categories mutableCopy];
        g_active_modes = [g_undo_modes mutableCopy];

        g_undo_categories = curCats;
        g_undo_modes = curModes;

        save_categories();
        save_active_modes();
        update_touchbar_items_and_refresh();
        [self updateCheckboxesInWindow];
        [self refreshPreview];
    }
}

+ (void)openNativePalette:(id)sender {
    if (g_config_window) {
        [g_config_window close];
        g_config_window = nil;
    }
    ensure_allowed_identifiers();
    if (g_touchbar) {
        g_touchbar.customizationIdentifier = @"org.gnome.Calculator.TouchBar";
        g_touchbar.customizationAllowedItemIdentifiers = g_touchbar_allowed_identifiers;
        for (NSWindow *win in [NSApp windows]) {
            win.touchBar.customizationIdentifier = @"org.gnome.Calculator.TouchBar";
            win.touchBar.customizationAllowedItemIdentifiers = g_touchbar_allowed_identifiers;
        }
    }
    if ([NSApp respondsToSelector:@selector(toggleTouchBarCustomizationPalette:)]) {
        [NSApp toggleTouchBarCustomizationPalette:sender];
    }
}

+ (void)closeConfigWindow:(id)sender {
    if (g_config_window) {
        [g_config_window close];
        g_config_window = nil;
    }
}

@end

#pragma mark - MacOSActionBridge & TouchBarDelegate

@interface MacOSActionBridge : NSObject <NSTouchBarDelegate>
@property (nonatomic, weak) NSSegmentedControl *modeSegmentedControl;
@property (nonatomic, weak) NSSegmentedControl *baseSegmentedControl;
- (void)menuItemTriggered:(id)sender;
- (void)touchBarButtonTriggered:(id)sender;
- (void)touchBarModeChanged:(NSSegmentedControl *)sender;
- (void)touchBarBaseChanged:(NSSegmentedControl *)sender;
- (void)openTouchBarConfig:(id)sender;
- (void)openNativeTouchBarPalette:(id)sender;
@end

@implementation MacOSActionBridge

- (void)menuItemTriggered:(id)sender {
    if (!g_action_callback) return;
    NSMenuItem *item = (NSMenuItem *)sender;
    NSString *action = item.representedObject;
    if (action) {
        NSArray *parts = [action componentsSeparatedByString:@"::"];
        if (parts.count == 2) {
            g_action_callback([parts[0] UTF8String], [parts[1] UTF8String]);
        } else {
            g_action_callback([action UTF8String], "");
        }
        wakeup_cocoa_and_glib();
    }
}

static void wakeup_cocoa_and_glib(void) {
    // Post an ApplicationDefined event to immediately wake up [NSApp nextEventMatchingMask:untilDate:[distantFuture]]
    // inside GDK's poll_func without waiting for another user keyboard or mouse event!
    NSEvent *event = [NSEvent otherEventWithType:NSEventTypeApplicationDefined
                                        location:NSZeroPoint
                                   modifierFlags:0
                                       timestamp:0
                                    windowNumber:0
                                         context:nil
                                         subtype:0
                                           data1:0
                                           data2:0];
    [NSApp postEvent:event atStart:NO];
    g_main_context_wakeup(NULL);
}

- (void)touchBarButtonTriggered:(id)sender {
    if (!g_action_callback) return;
    NSButton *button = (NSButton *)sender;
    NSString *action = button.identifier;
    if (action) {
        NSArray *parts = [action componentsSeparatedByString:@"::"];
        if (parts.count == 2) {
            g_action_callback([parts[0] UTF8String], [parts[1] UTF8String]);
        } else {
            g_action_callback([action UTF8String], "");
        }
        wakeup_cocoa_and_glib();
    }
}

static BOOL g_is_handling_touchbar_mode = NO;

- (void)touchBarModeChanged:(NSSegmentedControl *)sender {
    if (!g_action_callback) return;
    load_active_modes();
    NSInteger sel = sender.selectedSegment;
    if (sel >= 0 && sel < (NSInteger)g_active_modes.count) {
        NSString *chosenMode = g_active_modes[sel];
        if ([chosenMode isEqualToString:g_current_mode]) {
            return;
        }
        g_current_mode = chosenMode;

        // Dispatch to next runloop tick so AppKit Touch Bar completes touch tracking without stalling
        dispatch_async(dispatch_get_main_queue(), ^{
            g_is_handling_touchbar_mode = YES;
            g_action_callback("mode", [chosenMode UTF8String]);
            g_is_handling_touchbar_mode = NO;
            wakeup_cocoa_and_glib();
        });
        wakeup_cocoa_and_glib();
    }
}

- (void)touchBarBaseChanged:(NSSegmentedControl *)sender {
    if (!g_action_callback) return;
    NSInteger sel = sender.selectedSegment;
    const char *base = "10";
    if (sel == 0) base = "16";
    else if (sel == 1) base = "10";
    else if (sel == 2) base = "8";
    else if (sel == 3) base = "2";

    dispatch_async(dispatch_get_main_queue(), ^{
        g_action_callback("base", base);
        wakeup_cocoa_and_glib();
    });
    wakeup_cocoa_and_glib();
}

- (void)openTouchBarConfig:(id)sender {
    [TouchBarConfigController showConfigWindow];
}

- (void)openNativeTouchBarPalette:(id)sender {
    ensure_allowed_identifiers();
    if (g_touchbar) {
        g_touchbar.customizationIdentifier = @"org.gnome.Calculator.TouchBar";
        g_touchbar.customizationAllowedItemIdentifiers = g_touchbar_allowed_identifiers;
        for (NSWindow *win in [NSApp windows]) {
            win.touchBar.customizationIdentifier = @"org.gnome.Calculator.TouchBar";
            win.touchBar.customizationAllowedItemIdentifiers = g_touchbar_allowed_identifiers;
        }
    }
    if ([NSApp respondsToSelector:@selector(toggleTouchBarCustomizationPalette:)]) {
        [NSApp toggleTouchBarCustomizationPalette:sender];
    }
}

#pragma mark - Helper

static NSCustomTouchBarItem *make_button_item(NSTouchBarItemIdentifier idf, NSString *title, NSString *action, NSString *label, NSColor *bezelColor, id target, SEL actionSel) {
    NSCustomTouchBarItem *item = [[NSCustomTouchBarItem alloc] initWithIdentifier:idf];
    item.customizationLabel = label;
    NSButton *btn = [NSButton buttonWithTitle:title target:target action:actionSel];
    btn.identifier = action;
    if (bezelColor) {
        btn.bezelColor = bezelColor;
    }
    item.view = btn;
    return item;
}

#pragma mark - NSTouchBarDelegate

- (NSTouchBarItem *)touchBar:(NSTouchBar *)touchBar makeItemForIdentifier:(NSTouchBarItemIdentifier)identifier {
    // Primary Controls
    if ([identifier isEqualToString:TBItemClear]) {
        return make_button_item(identifier, @"C", @"clear::", @"Clear (C)", [NSColor systemRedColor], self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemUndo]) {
        return make_button_item(identifier, @"⌫", @"backspace::", @"Backspace (⌫)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemModes]) {
        load_active_modes();
        NSCustomTouchBarItem *item = [[NSCustomTouchBarItem alloc] initWithIdentifier:identifier];
        item.customizationLabel = @"Modus-Wähler (Modes)";
        
        NSMutableArray *labels = [NSMutableArray array];
        for (NSString *m in g_active_modes) {
            if ([m isEqualToString:@"basic"]) [labels addObject:@"Basic"];
            else if ([m isEqualToString:@"advanced"]) [labels addObject:@"Adv"];
            else if ([m isEqualToString:@"keyboard"]) [labels addObject:@"Keyb"];
            else if ([m isEqualToString:@"financial"]) [labels addObject:@"Fin"];
            else if ([m isEqualToString:@"programming"]) [labels addObject:@"Prog"];
            else if ([m isEqualToString:@"conversion"]) [labels addObject:@"Conv"];
        }
        if (labels.count == 0) {
            [labels addObject:@"Basic"];
        }

        NSSegmentedControl *seg = [NSSegmentedControl segmentedControlWithLabels:labels
                                                                   trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                         target:self
                                                                         action:@selector(touchBarModeChanged:)];
        NSUInteger idx = [g_active_modes indexOfObject:g_current_mode];
        seg.selectedSegment = (idx != NSNotFound) ? idx : 0;
        self.modeSegmentedControl = seg;
        item.view = seg;
        return item;
    }
    if ([identifier isEqualToString:TBItemBases]) {
        NSCustomTouchBarItem *item = [[NSCustomTouchBarItem alloc] initWithIdentifier:identifier];
        item.customizationLabel = @"Base Selector (HEX/DEC/OCT/BIN)";
        NSSegmentedControl *bases = [NSSegmentedControl segmentedControlWithLabels:@[@"HEX", @"DEC", @"OCT", @"BIN"]
                                                                      trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                            target:self
                                                                            action:@selector(touchBarBaseChanged:)];
        bases.selectedSegment = 1; // DEC
        self.baseSegmentedControl = bases;
        item.view = bases;
        return item;
    }

    // Arithmetic
    if ([identifier isEqualToString:TBItemOpAdd]) {
        return make_button_item(identifier, @"+", @"insert::+", @"Add (+)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpSub]) {
        return make_button_item(identifier, @"−", @"insert::−", @"Subtract (−)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpMul]) {
        return make_button_item(identifier, @"×", @"insert::×", @"Multiply (×)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpDiv]) {
        return make_button_item(identifier, @"÷", @"insert::÷", @"Divide (÷)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpEqual]) {
        return make_button_item(identifier, @"=", @"solve::", @"Equals (=)", [NSColor systemOrangeColor], self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpPercent]) {
        return make_button_item(identifier, @"%", @"insert::%", @"Percentage (%)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpLParen]) {
        return make_button_item(identifier, @"(", @"insert::(", @"Open Parenthesis (", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpRParen]) {
        return make_button_item(identifier, @")", @"insert::)", @"Close Parenthesis )", nil, self, @selector(touchBarButtonTriggered:));
    }

    // Advanced & Powers
    if ([identifier isEqualToString:TBItemOpPow]) {
        return make_button_item(identifier, @"xʸ", @"insert::^", @"Power (xʸ)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpSquare]) {
        return make_button_item(identifier, @"x²", @"insert::²", @"Square (x²)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpCube]) {
        return make_button_item(identifier, @"x³", @"insert::³", @"Cube (x³)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpSqrt]) {
        return make_button_item(identifier, @"√", @"insert::√(", @"Square Root (√)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpCbrt]) {
        return make_button_item(identifier, @"∛", @"insert::∛(", @"Cube Root (∛)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpFact]) {
        return make_button_item(identifier, @"!", @"insert::!", @"Factorial (!)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemOpAbs]) {
        return make_button_item(identifier, @"|x|", @"insert::|", @"Absolute Value (|x|)", nil, self, @selector(touchBarButtonTriggered:));
    }

    // Trigonometry
    if ([identifier isEqualToString:TBItemFnSin]) {
        return make_button_item(identifier, @"sin", @"insert::sin(", @"Sine (sin)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnCos]) {
        return make_button_item(identifier, @"cos", @"insert::cos(", @"Cosine (cos)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnTan]) {
        return make_button_item(identifier, @"tan", @"insert::tan(", @"Tangent (tan)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnAsin]) {
        return make_button_item(identifier, @"sin⁻¹", @"insert::asin(", @"Inverse Sine (sin⁻¹)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnAcos]) {
        return make_button_item(identifier, @"cos⁻¹", @"insert::acos(", @"Inverse Cosine (cos⁻¹)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnAtan]) {
        return make_button_item(identifier, @"tan⁻¹", @"insert::atan(", @"Inverse Tangent (tan⁻¹)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnSinh]) {
        return make_button_item(identifier, @"sinh", @"insert::sinh(", @"Hyperbolic Sine (sinh)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnCosh]) {
        return make_button_item(identifier, @"cosh", @"insert::cosh(", @"Hyperbolic Cosine (cosh)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnTanh]) {
        return make_button_item(identifier, @"tanh", @"insert::tanh(", @"Hyperbolic Tangent (tanh)", nil, self, @selector(touchBarButtonTriggered:));
    }

    // Logarithms & Exponential
    if ([identifier isEqualToString:TBItemFnLn]) {
        return make_button_item(identifier, @"ln", @"insert::ln(", @"Natural Logarithm (ln)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnLog]) {
        return make_button_item(identifier, @"log", @"insert::log(", @"Logarithm (log)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnLog2]) {
        return make_button_item(identifier, @"log₂", @"insert::log₂(", @"Binary Logarithm (log₂)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemFnExp]) {
        return make_button_item(identifier, @"eˣ", @"insert::e^", @"Exponential (eˣ)", nil, self, @selector(touchBarButtonTriggered:));
    }

    // Constants
    if ([identifier isEqualToString:TBItemConstPi]) {
        return make_button_item(identifier, @"π", @"insert::π", @"Pi (π)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemConstE]) {
        return make_button_item(identifier, @"e", @"insert::e", @"Euler's Number (e)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemConstI]) {
        return make_button_item(identifier, @"i", @"insert::i", @"Imaginary Unit (i)", nil, self, @selector(touchBarButtonTriggered:));
    }

    // Programming
    if ([identifier isEqualToString:TBItemProgAnd]) {
        return make_button_item(identifier, @"AND", @"insert:: and ", @"Bitwise AND", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgOr]) {
        return make_button_item(identifier, @"OR", @"insert:: or ", @"Bitwise OR", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgXor]) {
        return make_button_item(identifier, @"XOR", @"insert:: xor ", @"Bitwise XOR", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgNot]) {
        return make_button_item(identifier, @"NOT", @"insert::not ", @"Bitwise NOT", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgShl]) {
        return make_button_item(identifier, @"«", @"insert:: « ", @"Bitwise Left Shift (<<)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgShr]) {
        return make_button_item(identifier, @"»", @"insert:: » ", @"Bitwise Right Shift (>>)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgMod]) {
        return make_button_item(identifier, @"MOD", @"insert:: mod ", @"Modulo (MOD)", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgHex]) {
        return make_button_item(identifier, @"HEX", @"base::16", @"Hexadecimal Base", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgDec]) {
        return make_button_item(identifier, @"DEC", @"base::10", @"Decimal Base", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgOct]) {
        return make_button_item(identifier, @"OCT", @"base::8", @"Octal Base", nil, self, @selector(touchBarButtonTriggered:));
    }
    if ([identifier isEqualToString:TBItemProgBin]) {
        return make_button_item(identifier, @"BIN", @"base::2", @"Binary Base", nil, self, @selector(touchBarButtonTriggered:));
    }

    // Groups
    if ([identifier isEqualToString:TBItemGroupOps]) {
        NSCustomTouchBarItem *item = [[NSCustomTouchBarItem alloc] initWithIdentifier:identifier];
        item.customizationLabel = @"Basic Operators Bar";
        NSStackView *stack = [[NSStackView alloc] init];
        stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
        stack.spacing = 6;
        NSArray *ops = @[
            @{@"label": @"(", @"action": @"insert::("},
            @{@"label": @")", @"action": @"insert::)"},
            @{@"label": @"÷", @"action": @"insert::÷"},
            @{@"label": @"×", @"action": @"insert::×"},
            @{@"label": @"−", @"action": @"insert::−"},
            @{@"label": @"+", @"action": @"insert::+"},
            @{@"label": @"=", @"action": @"solve::"},
        ];
        for (NSDictionary *d in ops) {
            NSButton *b = [NSButton buttonWithTitle:d[@"label"] target:self action:@selector(touchBarButtonTriggered:)];
            b.identifier = d[@"action"];
            if ([d[@"label"] isEqualToString:@"="]) {
                b.bezelColor = [NSColor systemOrangeColor];
            }
            [stack addArrangedSubview:b];
        }
        item.view = stack;
        return item;
    }

    if ([identifier isEqualToString:TBItemGroupSci]) {
        NSCustomTouchBarItem *item = [[NSCustomTouchBarItem alloc] initWithIdentifier:identifier];
        item.customizationLabel = @"Scientific Functions Bar";
        NSStackView *stack = [[NSStackView alloc] init];
        stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
        stack.spacing = 6;
        NSArray *funcs = @[
            @{@"label": @"sin", @"action": @"insert::sin("},
            @{@"label": @"cos", @"action": @"insert::cos("},
            @{@"label": @"tan", @"action": @"insert::tan("},
            @{@"label": @"ln",  @"action": @"insert::ln("},
            @{@"label": @"log", @"action": @"insert::log("},
            @{@"label": @"√",   @"action": @"insert::√("},
            @{@"label": @"x²",  @"action": @"insert::²"},
            @{@"label": @"π",   @"action": @"insert::π"},
        ];
        for (NSDictionary *d in funcs) {
            NSButton *b = [NSButton buttonWithTitle:d[@"label"] target:self action:@selector(touchBarButtonTriggered:)];
            b.identifier = d[@"action"];
            [stack addArrangedSubview:b];
        }
        item.view = stack;
        return item;
    }

    if ([identifier isEqualToString:TBItemGroupProg]) {
        NSCustomTouchBarItem *item = [[NSCustomTouchBarItem alloc] initWithIdentifier:identifier];
        item.customizationLabel = @"Bitwise Operators Bar";
        NSStackView *stack = [[NSStackView alloc] init];
        stack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
        stack.spacing = 6;
        NSArray *bitwise = @[
            @{@"label": @"AND", @"action": @"insert:: and "},
            @{@"label": @"OR",  @"action": @"insert:: or "},
            @{@"label": @"XOR", @"action": @"insert:: xor "},
            @{@"label": @"NOT", @"action": @"insert::not "},
            @{@"label": @"«",   @"action": @"insert:: « "},
            @{@"label": @"»",   @"action": @"insert:: » "},
        ];
        for (NSDictionary *d in bitwise) {
            NSButton *b = [NSButton buttonWithTitle:d[@"label"] target:self action:@selector(touchBarButtonTriggered:)];
            b.identifier = d[@"action"];
            [stack addArrangedSubview:b];
        }
        item.view = stack;
        return item;
    }

    return nil;
}

@end

static MacOSActionBridge *g_bridge = nil;

static NSArray<NSString *> *build_items_for_categories(NSDictionary<NSString *, NSNumber *> *cats) {
    NSMutableArray<NSString *> *items = [NSMutableArray array];

    // Always start with Clear and Undo
    [items addObject:TBItemClear];
    [items addObject:TBItemUndo];

    if ([cats[kCatModes] boolValue]) {
        [items addObject:TBItemModes];
    }

    if ([cats[kCatProgBases] boolValue]) {
        [items addObject:TBItemBases];
    }

    if ([cats[kCatParens] boolValue]) {
        [items addObject:TBItemOpLParen];
        [items addObject:TBItemOpRParen];
        [items addObject:TBItemOpPercent];
    }

    if ([cats[kCatPowers] boolValue]) {
        [items addObject:TBItemOpPow];
        [items addObject:TBItemOpSquare];
        [items addObject:TBItemOpSqrt];
        [items addObject:TBItemOpFact];
        [items addObject:TBItemOpAbs];
    }

    if ([cats[kCatTrig] boolValue]) {
        [items addObject:TBItemFnSin];
        [items addObject:TBItemFnCos];
        [items addObject:TBItemFnTan];
    }

    if ([cats[kCatLog] boolValue]) {
        [items addObject:TBItemFnLn];
        [items addObject:TBItemFnLog];
    }

    if ([cats[kCatConst] boolValue]) {
        [items addObject:TBItemConstPi];
        [items addObject:TBItemConstE];
    }

    if ([cats[kCatProgOps] boolValue]) {
        [items addObject:TBItemProgAnd];
        [items addObject:TBItemProgOr];
        [items addObject:TBItemProgXor];
        [items addObject:TBItemProgNot];
        [items addObject:TBItemProgShl];
        [items addObject:TBItemProgShr];
    }

    if ([cats[kCatBasicOps] boolValue]) {
        [items addObject:TBItemOpDiv];
        [items addObject:TBItemOpMul];
        [items addObject:TBItemOpSub];
        [items addObject:TBItemOpAdd];
        [items addObject:TBItemOpEqual];
    }

    return items;
}

static void update_touchbar_items_and_refresh(void) {
    load_categories();
    load_active_modes();
    ensure_allowed_identifiers();
    NSArray<NSString *> *items = build_items_for_categories(g_categories);

    // Remove any persisted macOS custom layout keys from NSUserDefaults so Schnell-Menü choices take immediate effect
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    for (NSString *k in [[ud dictionaryRepresentation] allKeys]) {
        if ([k hasPrefix:@"NSTouchBarConfig:"] || [k containsString:@"TouchBar"]) {
            if (![k isEqualToString:kTouchBarConfigKey] && ![k isEqualToString:kTouchBarModesKey]) {
                [ud removeObjectForKey:k];
            }
        }
    }
    [ud synchronize];

    // Create fresh NSTouchBar instance without customizationIdentifier.
    // Leaving customizationIdentifier nil forces AppKit to directly display defaultItemIdentifiers
    // without checking any cached/customized layouts!
    NSTouchBar *newBar = [[NSTouchBar alloc] init];
    newBar.delegate = g_bridge;
    newBar.defaultItemIdentifiers = items;

    g_touchbar = newBar;

    [NSApplication sharedApplication].touchBar = g_touchbar;
    for (NSWindow *win in [NSApp windows]) {
        win.touchBar = g_touchbar;
    }
    if (g_config_window) {
        g_config_window.touchBar = g_touchbar;
    }
}

static void setup_touchbar(void) {
    load_categories();
    load_active_modes();
    ensure_allowed_identifiers();

    if (!g_bridge) {
        g_bridge = [[MacOSActionBridge alloc] init];
    }
    
    g_touchbar = [[NSTouchBar alloc] init];
    g_touchbar.delegate = g_bridge;
    g_touchbar.defaultItemIdentifiers = build_items_for_categories(g_categories);

    [NSApplication sharedApplication].touchBar = g_touchbar;
    for (NSWindow *win in [NSApp windows]) {
        win.touchBar = g_touchbar;
    }
}

static NSMenu *g_main_menu = nil;

static void setup_native_menu(void) {
    if (g_main_menu) {
        [NSApp setMainMenu:g_main_menu];
        return;
    }

    NSMenu *mainMenu = [[NSMenu alloc] initWithTitle:@"MainMenu"];
    
    // 1. Application Menu (Calculator)
    NSMenuItem *appMenuItem = [[NSMenuItem alloc] init];
    appMenuItem.title = @"Calculator";
    NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"Calculator"];
    
    NSMenuItem *aboutItem = [[NSMenuItem alloc] initWithTitle:@"About Calculator" action:@selector(menuItemTriggered:) keyEquivalent:@""];
    aboutItem.target = g_bridge;
    aboutItem.representedObject = @"about::";
    [appMenu addItem:aboutItem];
    
    [appMenu addItem:[NSMenuItem separatorItem]];
    
    NSMenuItem *prefsItem = [[NSMenuItem alloc] initWithTitle:@"Preferences…" action:@selector(menuItemTriggered:) keyEquivalent:@","];
    prefsItem.target = g_bridge;
    prefsItem.representedObject = @"preferences::";
    [appMenu addItem:prefsItem];

    NSMenuItem *custTBAppItem = [[NSMenuItem alloc] initWithTitle:@"Customize Touch Bar…" action:@selector(openTouchBarConfig:) keyEquivalent:@""];
    custTBAppItem.target = g_bridge;
    [appMenu addItem:custTBAppItem];
    
    [appMenu addItem:[NSMenuItem separatorItem]];
    
    NSMenuItem *hideItem = [[NSMenuItem alloc] initWithTitle:@"Hide Calculator" action:@selector(hide:) keyEquivalent:@"h"];
    [appMenu addItem:hideItem];
    
    NSMenuItem *hideOthers = [[NSMenuItem alloc] initWithTitle:@"Hide Others" action:@selector(hideOtherApplications:) keyEquivalent:@"h"];
    hideOthers.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
    [appMenu addItem:hideOthers];
    
    NSMenuItem *showAll = [[NSMenuItem alloc] initWithTitle:@"Show All" action:@selector(unhideAllApplications:) keyEquivalent:@""];
    [appMenu addItem:showAll];
    
    [appMenu addItem:[NSMenuItem separatorItem]];
    
    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"Quit Calculator" action:@selector(menuItemTriggered:) keyEquivalent:@"q"];
    quitItem.target = g_bridge;
    quitItem.representedObject = @"quit::";
    [appMenu addItem:quitItem];
    
    appMenuItem.submenu = appMenu;
    [mainMenu addItem:appMenuItem];
    
    // 2. File Menu (Ablage)
    NSMenuItem *fileMenuItem = [[NSMenuItem alloc] init];
    fileMenuItem.title = @"File";
    NSMenu *fileMenu = [[NSMenu alloc] initWithTitle:@"File"];
    
    NSMenuItem *newItem = [[NSMenuItem alloc] initWithTitle:@"New Window" action:@selector(menuItemTriggered:) keyEquivalent:@"n"];
    newItem.target = g_bridge;
    newItem.representedObject = @"new-window::";
    [fileMenu addItem:newItem];
    
    NSMenuItem *closeItem = [[NSMenuItem alloc] initWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
    [fileMenu addItem:closeItem];
    
    fileMenuItem.submenu = fileMenu;
    [mainMenu addItem:fileMenuItem];
    
    // 3. Edit Menu (Bearbeiten)
    NSMenuItem *editMenuItem = [[NSMenuItem alloc] init];
    editMenuItem.title = @"Edit";
    NSMenu *editMenu = [[NSMenu alloc] initWithTitle:@"Edit"];
    
    NSMenuItem *undoItem = [[NSMenuItem alloc] initWithTitle:@"Undo" action:@selector(menuItemTriggered:) keyEquivalent:@"z"];
    undoItem.target = g_bridge;
    undoItem.representedObject = @"undo::";
    [editMenu addItem:undoItem];
    
    NSMenuItem *redoItem = [[NSMenuItem alloc] initWithTitle:@"Redo" action:@selector(menuItemTriggered:) keyEquivalent:@"Z"];
    redoItem.target = g_bridge;
    redoItem.representedObject = @"redo::";
    [editMenu addItem:redoItem];
    
    [editMenu addItem:[NSMenuItem separatorItem]];
    
    NSMenuItem *cutItem = [[NSMenuItem alloc] initWithTitle:@"Cut" action:@selector(menuItemTriggered:) keyEquivalent:@"x"];
    cutItem.target = g_bridge;
    cutItem.representedObject = @"cut::";
    [editMenu addItem:cutItem];
    
    NSMenuItem *copyItem = [[NSMenuItem alloc] initWithTitle:@"Copy" action:@selector(menuItemTriggered:) keyEquivalent:@"c"];
    copyItem.target = g_bridge;
    copyItem.representedObject = @"copy::";
    [editMenu addItem:copyItem];

    NSMenuItem *copyLatexItem = [[NSMenuItem alloc] initWithTitle:@"Copy as LaTeX" action:@selector(menuItemTriggered:) keyEquivalent:@"C"];
    copyLatexItem.target = g_bridge;
    copyLatexItem.representedObject = @"copy-latex::";
    [editMenu addItem:copyLatexItem];

    NSMenuItem *copyCommaItem = [[NSMenuItem alloc] initWithTitle:@"Copy with Comma (DE)" action:@selector(menuItemTriggered:) keyEquivalent:@""];
    copyCommaItem.target = g_bridge;
    copyCommaItem.representedObject = @"copy-comma::";
    [editMenu addItem:copyCommaItem];
    
    NSMenuItem *pasteItem = [[NSMenuItem alloc] initWithTitle:@"Paste" action:@selector(menuItemTriggered:) keyEquivalent:@"v"];
    pasteItem.target = g_bridge;
    pasteItem.representedObject = @"paste::";
    [editMenu addItem:pasteItem];
    
    NSMenuItem *selectAllItem = [[NSMenuItem alloc] initWithTitle:@"Select All" action:@selector(menuItemTriggered:) keyEquivalent:@"a"];
    selectAllItem.target = g_bridge;
    selectAllItem.representedObject = @"select-all::";
    [editMenu addItem:selectAllItem];
    
    [editMenu addItem:[NSMenuItem separatorItem]];
    
    NSMenuItem *clearHistItem = [[NSMenuItem alloc] initWithTitle:@"Clear History" action:@selector(menuItemTriggered:) keyEquivalent:@"\b"];
    clearHistItem.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
    clearHistItem.target = g_bridge;
    clearHistItem.representedObject = @"clear-history::";
    [editMenu addItem:clearHistItem];
    
    editMenuItem.submenu = editMenu;
    [mainMenu addItem:editMenuItem];

    // 4. View Menu (Darstellung)
    NSMenuItem *viewMenuItem = [[NSMenuItem alloc] init];
    viewMenuItem.title = @"View";
    NSMenu *viewMenu = [[NSMenu alloc] initWithTitle:@"View"];

    NSMenuItem *customizeTBViewItem = [[NSMenuItem alloc] initWithTitle:@"Customize Touch Bar…" action:@selector(openTouchBarConfig:) keyEquivalent:@"t"];
    customizeTBViewItem.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
    customizeTBViewItem.target = g_bridge;
    [viewMenu addItem:customizeTBViewItem];

    NSMenuItem *nativeTBPaletteItem = [[NSMenuItem alloc] initWithTitle:@"macOS Drag & Drop Palette…" action:@selector(openNativeTouchBarPalette:) keyEquivalent:@""];
    nativeTBPaletteItem.target = g_bridge;
    [viewMenu addItem:nativeTBPaletteItem];

    [viewMenu addItem:[NSMenuItem separatorItem]];

    // Number Format submenu
    NSMenuItem *numFmtItem = [[NSMenuItem alloc] initWithTitle:@"Number Format" action:nil keyEquivalent:@""];
    NSMenu *numFmtMenu = [[NSMenu alloc] initWithTitle:@"Number Format"];
    NSArray *numFmts = @[
        @{@"title": @"Automatic",              @"param": @"automatic"},
        @{@"title": @"Normal (0.000001)",      @"param": @"fixed"},
        @{@"title": @"Scientific (1×10⁻⁷)",    @"param": @"scientific"},
        @{@"title": @"Engineering (100×10⁻⁹)", @"param": @"engineering"},
    ];
    for (NSDictionary *f in numFmts) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:f[@"title"] action:@selector(menuItemTriggered:) keyEquivalent:@""];
        item.target = g_bridge;
        item.representedObject = [NSString stringWithFormat:@"number-format::%@", f[@"param"]];
        [numFmtMenu addItem:item];
    }
    numFmtItem.submenu = numFmtMenu;
    [viewMenu addItem:numFmtItem];

    // Angle Units submenu
    NSMenuItem *angleItem = [[NSMenuItem alloc] initWithTitle:@"Angle Units" action:nil keyEquivalent:@""];
    NSMenu *angleMenu = [[NSMenu alloc] initWithTitle:@"Angle Units"];
    NSArray *angles = @[
        @{@"title": @"Degrees",  @"param": @"degrees"},
        @{@"title": @"Radians",  @"param": @"radians"},
        @{@"title": @"Gradians", @"param": @"gradians"},
    ];
    for (NSDictionary *a in angles) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:a[@"title"] action:@selector(menuItemTriggered:) keyEquivalent:@""];
        item.target = g_bridge;
        item.representedObject = [NSString stringWithFormat:@"angle-units::%@", a[@"param"]];
        [angleMenu addItem:item];
    }
    angleItem.submenu = angleMenu;
    [viewMenu addItem:angleItem];

    viewMenuItem.submenu = viewMenu;
    [mainMenu addItem:viewMenuItem];
    
    // 5. Mode Menu (Modus)
    NSMenuItem *modeMenuItem = [[NSMenuItem alloc] init];
    modeMenuItem.title = @"Mode";
    NSMenu *modeMenu = [[NSMenu alloc] initWithTitle:@"Mode"];
    
    NSArray *modes = @[
        @{@"title": @"Basic", @"key": @"b", @"param": @"basic"},
        @{@"title": @"Advanced", @"key": @"a", @"param": @"advanced"},
        @{@"title": @"Financial", @"key": @"f", @"param": @"financial"},
        @{@"title": @"Programming", @"key": @"p", @"param": @"programming"},
        @{@"title": @"Keyboard", @"key": @"k", @"param": @"keyboard"},
        @{@"title": @"Conversion", @"key": @"c", @"param": @"conversion"},
    ];
    
    for (NSDictionary *m in modes) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:m[@"title"] action:@selector(menuItemTriggered:) keyEquivalent:m[@"key"]];
        item.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
        item.target = g_bridge;
        item.representedObject = [NSString stringWithFormat:@"mode::%@", m[@"param"]];
        [modeMenu addItem:item];
    }
    
    modeMenuItem.submenu = modeMenu;
    [mainMenu addItem:modeMenuItem];
    
    // 6. Window Menu (Fenster)
    NSMenuItem *windowMenuItem = [[NSMenuItem alloc] init];
    windowMenuItem.title = @"Window";
    NSMenu *windowMenu = [[NSMenu alloc] initWithTitle:@"Window"];
    
    NSMenuItem *minimizeItem = [[NSMenuItem alloc] initWithTitle:@"Minimize" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    [windowMenu addItem:minimizeItem];
    
    NSMenuItem *zoomItem = [[NSMenuItem alloc] initWithTitle:@"Zoom" action:@selector(performZoom:) keyEquivalent:@""];
    [windowMenu addItem:zoomItem];
    
    [windowMenu addItem:[NSMenuItem separatorItem]];
    
    NSMenuItem *frontItem = [[NSMenuItem alloc] initWithTitle:@"Bring All to Front" action:@selector(arrangeInFront:) keyEquivalent:@""];
    [windowMenu addItem:frontItem];
    
    windowMenuItem.submenu = windowMenu;
    [mainMenu addItem:windowMenuItem];
    [NSApp setWindowsMenu:windowMenu];

    // 7. Help Menu (Hilfe)
    NSMenuItem *helpMenuItem = [[NSMenuItem alloc] init];
    helpMenuItem.title = @"Help";
    NSMenu *helpMenu = [[NSMenu alloc] initWithTitle:@"Help"];
    
    NSMenuItem *helpItem = [[NSMenuItem alloc] initWithTitle:@"Calculator Help" action:@selector(menuItemTriggered:) keyEquivalent:@"?"];
    helpItem.target = g_bridge;
    helpItem.representedObject = @"help::";
    [helpMenu addItem:helpItem];
    
    NSMenuItem *shortcutsItem = [[NSMenuItem alloc] initWithTitle:@"Keyboard Shortcuts" action:@selector(menuItemTriggered:) keyEquivalent:@"/"];
    shortcutsItem.target = g_bridge;
    shortcutsItem.representedObject = @"shortcuts::";
    [helpMenu addItem:shortcutsItem];
    
    helpMenuItem.submenu = helpMenu;
    [mainMenu addItem:helpMenuItem];
    [NSApp setHelpMenu:helpMenu];
    
    g_main_menu = mainMenu;
    [NSApp setMainMenu:mainMenu];
}

static void setup_dock_icon(const char *exec_path) {
    NSApplication *app = [NSApplication sharedApplication];
    NSString *base_dir = [[NSString stringWithUTF8String:exec_path] stringByDeletingLastPathComponent];
    NSString *icon_path = [[base_dir stringByAppendingPathComponent:@"../Resources"] stringByAppendingPathComponent:@"AppIcon.icns"];
    if ([[NSFileManager defaultManager] fileExistsAtPath:icon_path]) {
        NSImage *icon = [[NSImage alloc] initWithContentsOfFile:icon_path];
        if (icon) {
            [app setApplicationIconImage:icon];
        }
    }
}

void macos_init_integration (const char *exec_path, MacOSActionCallback callback) {
    @autoreleasepool {
        g_action_callback = callback;
        if (!g_bridge) {
            g_bridge = [[MacOSActionBridge alloc] init];
        }

        setup_dock_icon(exec_path);
        setup_native_menu();
        setup_touchbar();

        // Ensure menu and Touch Bar are retained and attached on window events
        [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowDidBecomeKeyNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
            NSWindow *win = note.object;
            if (win && g_touchbar) {
                win.touchBar = g_touchbar;
            }
            if (g_main_menu && [NSApp mainMenu] != g_main_menu) {
                [NSApp setMainMenu:g_main_menu];
            }
        }];

        dispatch_async(dispatch_get_main_queue(), ^{
            setup_native_menu();
        });
    }
}

void macos_update_touchbar_mode (const char *mode) {
    @autoreleasepool {
        if (!mode) return;
        NSString *newMode = [NSString stringWithUTF8String:mode];
        g_current_mode = newMode;
        if (g_is_handling_touchbar_mode) {
            return;
        }
        load_active_modes();
        if (g_bridge && g_bridge.modeSegmentedControl && g_active_modes) {
            NSUInteger idx = [g_active_modes indexOfObject:g_current_mode];
            if (idx != NSNotFound && g_bridge.modeSegmentedControl.selectedSegment != (NSInteger)idx) {
                g_bridge.modeSegmentedControl.selectedSegment = idx;
            }
        }
    }
}

void macos_update_touchbar_base (int base) {
    @autoreleasepool {
        if (!g_bridge || !g_bridge.baseSegmentedControl) return;
        NSInteger idx = 1; // DEC
        if (base == 16) idx = 0;
        else if (base == 10) idx = 1;
        else if (base == 8) idx = 2;
        else if (base == 2) idx = 3;
        if (g_bridge.baseSegmentedControl.selectedSegment != idx) {
            g_bridge.baseSegmentedControl.selectedSegment = idx;
        }
    }
}

void macos_haptic_click (void) {
    // Disabled per user request (avoids double-click sensation with physical trackpad)
}

#else

void macos_init_integration (const char *exec_path, MacOSActionCallback callback) {
    (void)exec_path;
    (void)callback;
}

void macos_update_touchbar_mode (const char *mode) {
    (void)mode;
}

void macos_update_touchbar_base (int base) {
    (void)base;
}

void macos_haptic_click (void) {
}

#endif
