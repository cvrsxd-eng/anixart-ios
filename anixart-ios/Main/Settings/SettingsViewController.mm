//
//  ProfileEditViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 06.04.2025.
//

#import "PlayerViewController.h"
#import <Foundation/Foundation.h>
#import "SettingsViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "LoadableView.h"
#import "StringCvt.h"
#import "SettingsProfileViewController.h"
#import "CustomTableViewCells.h"
#import "AppDataController.h"
#import "SettingsAppearanceViewController.h"
#import "SettingsSecurityViewController.h"

@interface SettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) AppSettingsDataController* app_settings_controller;
@property(nonatomic, retain) UITableView* content_table_view;

@end

@implementation SettingsViewController

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _app_settings_controller = [[AppDataController sharedInstance] getSettingsController];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
}
-(void)imageDiagnostics {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Загрузка изображений" message:[LoadableImageView diagnostics] preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Очистить кэш" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [LoadableImageView clearImageCache];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}
-(void)setup {
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"photo"] style:UIBarButtonItemStylePlain target:self action:@selector(imageDiagnostics)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = @"Загрузка изображений";
    self.navigationItem.title = NSLocalizedString(@"app.settings.title", "");
    
    _content_table_view = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    _content_table_view.dataSource = self;
    _content_table_view.delegate = self;
    
    [self.view addSubview:_content_table_view];
    
    _content_table_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_content_table_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_content_table_view.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [_content_table_view.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [_content_table_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
}
-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    _content_table_view.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [_content_table_view reloadData];
}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)table { return 4; }
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section {
    const NSInteger rows[] = {1, 4, 2, 2};
    return rows[section];
}
-(CGFloat)tableView:(UITableView*)table heightForRowAtIndexPath:(NSIndexPath*)index {
    return 78;
}
-(NSString*)tableView:(UITableView*)table titleForFooterInSection:(NSInteger)section {
    if (section == 2) return NSLocalizedString(@"app.settings.alternative_connection.footer", @"");
    if (section == 3) {
        NSDictionary *info = NSBundle.mainBundle.infoDictionary;
        return [NSString stringWithFormat:@"Версия %@  Сборка %@",info[@"CFBundleShortVersionString"],info[@"CFBundleVersion"]];
    }
    return nil;
}
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)index {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"settings"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"settings"];
    cell.backgroundColor = [AppColorProvider foregroundColor1];
    cell.textLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
    cell.textLabel.textColor = [AppColorProvider textColor];
    cell.detailTextLabel.textColor = [AppColorProvider textSecondaryColor];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:14];
    cell.detailTextLabel.numberOfLines = 2;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    NSString *icon;
    if (index.section == 0) {
        icon = @"moon.fill";
        cell.textLabel.text = @"Тема приложения";
        using Theme = app_settings::Appearance::Theme;
        auto theme = [_app_settings_controller getTheme];
        cell.detailTextLabel.text = theme == Theme::System ? @"Системная" : (theme == Theme::Dark ? @"Тёмная" : @"Светлая");
    } else if (index.section == 1) {
        icon = @[@"bell.fill",@"play.circle.fill",@"paintpalette.fill",@"externaldrive.fill"][index.row];
        cell.textLabel.text = @[@"Уведомления",@"Воспроизведение",@"Внешний вид",@"Данные и память"][index.row];
        cell.detailTextLabel.text = @[@"Системные настройки iOS",@"Качество, скорость и переход к следующей серии",@"Тема и вид списков",@"Загрузка изображений и кэш"][index.row];
    } else if (index.section == 2 && !index.row) {
        icon = @"network";
        cell.textLabel.text = NSLocalizedString(@"app.settings.alternative_connection.name", @"");
        cell.detailTextLabel.text = @"Сервер API";
        UISwitch *toggle = [UISwitch new];
        toggle.on = [_app_settings_controller getAlternativeConnection];
        [toggle addTarget:self action:@selector(changeConnection:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.accessoryView = toggle;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (index.section == 2) {
        icon = @"photo.fill";
        cell.textLabel.text = @"Сервер постеров";
        cell.detailTextLabel.text = [self posterModeTitle];
    } else {
        if (index.row == 1) {
            icon = @"lock.fill";
            cell.textLabel.text = NSLocalizedString(@"app.settings.privacy_and_security.name", @"");
            cell.detailTextLabel.text = @"Почта и пароль";
        } else {
        icon = @"person.crop.circle.fill";
        cell.textLabel.text = NSLocalizedString(@"app.settings.profile.name", @"");
        cell.detailTextLabel.text = @"Редактировать профиль";
        }
    }
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightMedium];
    cell.imageView.image = [UIImage systemImageNamed:icon withConfiguration:size];
    cell.imageView.tintColor = [AppColorProvider primaryColor];
    return cell;
}
-(NSString*)posterModeTitle {
    NSInteger mode = [NSUserDefaults.standardUserDefaults integerForKey:@"images.posterMode"];
    return mode == 1 ? @"Исходный сервер" : (mode == 2 ? @"static.anixart.tv" : @"Автоматически");
}
-(void)changeConnection:(UISwitch*)toggle {
    [_app_settings_controller setAlternativeConnection:toggle.on];
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)index {
    [table deselectRowAtIndexPath:index animated:YES];
    if (index.section == 0) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Тема приложения" message:nil preferredStyle:UIAlertControllerStyleAlert];
        NSArray *names = @[@"Системная",@"Тёмная",@"Светлая"];
        for (NSInteger i=0; i<3; i++) {
            [sheet addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                using Theme = app_settings::Appearance::Theme;
                [self.app_settings_controller setTheme:(i==0 ? Theme::System : (i==1 ? Theme::Dark : Theme::Light))];
                [table reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:sheet animated:YES completion:nil];
    } else if (index.section == 1) {
        if (index.row == 0) [UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
        if (index.row == 1) [self.navigationController pushViewController:[PlaybackSettingsController new] animated:YES];
        if (index.row == 2) [self onAppearanceSelected];
        if (index.row == 3) [self imageDiagnostics];
    } else if (index.section == 2 && index.row == 1) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Сервер постеров" message:@"Автоматический режим пробует статический сервер, затем исходный. Для проверки обнови список." preferredStyle:UIAlertControllerStyleAlert];
        NSArray *names = @[@"Автоматически",@"Исходный сервер",@"static.anixart.tv"];
        for (NSInteger i=0;i<3;i++) {
            [sheet addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                [NSUserDefaults.standardUserDefaults setInteger:i forKey:@"images.posterMode"];
                [LoadableImageView clearImageCache];
                [table reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:sheet animated:YES completion:nil];
    } else if (index.section == 3) {
        if (index.row == 0) [self onProfileSelected];
        else [self onPrivacyAndSectitySelected];
    }
}
-(void)onProfileSelected {
    [self.navigationController pushViewController:[SettingsProfileViewController new] animated:YES];
}
-(void)onPrivacyAndSectitySelected {
    [self.navigationController pushViewController:[SettingsSecurityViewController new] animated:YES];
}
-(void)onAppearanceSelected {
    [self.navigationController pushViewController:[SettingsAppearanceViewController new] animated:YES];
}

@end
