//
//  AppUIColor.m
//  iOSAnixart
//
//  Created by Toilettrauma on 18.08.2024.
//

#import <Foundation/Foundation.h>
#import "AppColor.h"

static UIColor* RGBColor(unsigned hex) {
    return [UIColor colorWithRed:((hex >> 16) & 255) / 255.0
                          green:((hex >> 8) & 255) / 255.0
                           blue:(hex & 255) / 255.0 alpha:1];
}

@implementation AppDefaultDarkTheme
-(UIColor*)backgroundColor {
    return RGBColor(0x121212);
}
-(UIColor*)foregroundColor1 {
    return RGBColor(0x252525);
}
-(UIColor*)foregroundColor2 {
    return RGBColor(0x303030);
}
-(UIColor*)primaryColor {
    return RGBColor(0xE8DEF7);
}
-(UIColor*)secondaryColor {
    return [UIColor systemRedColor];
}
-(UIColor*)alertColor {
    return [UIColor systemRedColor];
}
-(UIColor*)successColor {
    return [UIColor systemGreenColor];
}
-(UIColor*)idleColor {
    return [UIColor systemOrangeColor];
}
-(UIColor*)textColor {
    return [UIColor whiteColor];
}
-(UIColor*)textSecondaryColor {
    return [UIColor lightGrayColor];
}
-(UIColor*)textShyColor {
    return [UIColor grayColor];
}
@end

@implementation AppDefaultLightTheme
-(UIColor*)backgroundColor {
    return RGBColor(0xFFFFFF);
}
-(UIColor*)foregroundColor1 {
    return RGBColor(0xF5F5F5);
}
-(UIColor*)foregroundColor2 {
    return RGBColor(0xEDEDED);
}
-(UIColor*)primaryColor {
    return RGBColor(0xF04E5C);
}
-(UIColor*)secondaryColor {
    return [UIColor systemRedColor];
}
-(UIColor*)alertColor {
    return [UIColor systemRedColor];
}
-(UIColor*)successColor {
    return [UIColor systemGreenColor];
}
-(UIColor*)idleColor {
    return [UIColor systemOrangeColor];
}
-(UIColor*)textColor {
    return [UIColor blackColor];
}
-(UIColor*)textSecondaryColor {
    return [UIColor darkGrayColor];
}
-(UIColor*)textShyColor {
    return [UIColor grayColor];
}
@end

struct AppThemes {
    id<AppColorTheme> light;
    id<AppColorTheme> dark;
};
@implementation AppColorProvider
static UIUserInterfaceStyle default_style = UIUserInterfaceStyleDark;
static AppThemes app_themes = {
    .light = [AppDefaultLightTheme new],
    .dark = [AppDefaultDarkTheme new]
};

+(id<AppColorTheme>)getThemeForStyle:(UIUserInterfaceStyle)style {
    auto getTheme = [](const UIUserInterfaceStyle style) -> id<AppColorTheme> {
        switch (style) {
            case UIUserInterfaceStyleLight:
                return app_themes.light;
            case UIUserInterfaceStyleDark:
                return app_themes.dark;
            default:
                return nil;
        }
    };
    id<AppColorTheme> theme = getTheme(style);
    if (!theme) {
        // Unspecified
        theme = getTheme(default_style);
    }
    return theme;
}
+(void)setTheme:(id<AppColorTheme>)theme forStyle:(UIUserInterfaceStyle)style {
    switch (style) {
        case UIUserInterfaceStyleLight:
            app_themes.light = theme;
            return;
        case UIUserInterfaceStyleDark:
            app_themes.dark = theme;
            return;
        default:
            return;
    }
}
+(UIColor*)colorFromThemeDynamic:(app_theme_color_getter_t)getter {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* trait_collection) {
        id<AppColorTheme> theme = [self getThemeForStyle:trait_collection.userInterfaceStyle];
        return getter(theme);
    }];
}

// Filled controls use the theme's normal foreground (white in dark mode).
+(UIColor*)controlSurface {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return RGBColor(traits.userInterfaceStyle == UIUserInterfaceStyleDark ? 0x59486D : 0xFFDAD7);
    }];
}
// Anixart day/night resources for navigation and search.
+(UIColor*)navigationSurface {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return RGBColor(traits.userInterfaceStyle == UIUserInterfaceStyleDark ? 0x252525 : 0xFFFFFF);
    }];
}
+(UIColor*)navigationActive {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return RGBColor(traits.userInterfaceStyle == UIUserInterfaceStyleDark ? 0xE8DEF7 : 0xF04E6C);
    }];
}
+(UIColor*)navigationInactive {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return RGBColor(traits.userInterfaceStyle == UIUserInterfaceStyleDark ? 0x9E9E9E : 0x757575);
    }];
}
+(UIColor*)selectionSurface {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return RGBColor(traits.userInterfaceStyle == UIUserInterfaceStyleDark ? 0x494458 : 0xFFDAD7);
    }];
}
+(UIColor*)searchSurface {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return RGBColor(traits.userInterfaceStyle == UIUserInterfaceStyleDark ? 0x252525 : 0xF5F5F5);
    }];
}
+(UIColor*)backgroundColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme backgroundColor];
    }];
}
+(UIColor*)foregroundColor1 {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme foregroundColor1];
    }];
}
+(UIColor*)foregroundColor2 {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme foregroundColor2];
    }];
}
+(UIColor*)primaryColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme primaryColor];
    }];
}
+(UIColor*)secondaryColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme secondaryColor];
    }];
}
+(UIColor*)alertColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme alertColor];
    }];
}
+(UIColor*)successColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme successColor];
    }];
}
+(UIColor*)idleColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme idleColor];
    }];
}
+(UIColor*)textColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme textColor];
    }];
}
+(UIColor*)textSecondaryColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme textSecondaryColor];
    }];
}
+(UIColor*)textShyColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme textShyColor];
    }];
}
@end
