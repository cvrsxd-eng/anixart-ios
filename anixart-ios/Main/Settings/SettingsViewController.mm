//
//  ProfileEditViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 06.04.2025.
//

#import "PlayerViewController.h"
#import <Foundation/Foundation.h>
#import "SettingsViewController.h"
#import "ProfileListsPageViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "LoadableView.h"
#import "StringCvt.h"
#import "SettingsProfileViewController.h"
#import "CustomTableViewCells.h"
#import "AppDataController.h"
#import "SettingsAppearanceViewController.h"
#import "SettingsSecurityViewController.h"

@interface AXSettingsRow : UITableViewCell
@end
@implementation AXSettingsRow
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat height = self.contentView.bounds.size.height;
    self.imageView.frame = CGRectMake(16,floor((height-40)/2),40,40);
    self.imageView.contentMode = UIViewContentModeCenter;
    self.imageView.layer.cornerRadius = 20;
    self.imageView.clipsToBounds = YES;
    self.imageView.backgroundColor = [AppColorProvider selectionSurface];
    CGFloat width = MAX(1,self.contentView.bounds.size.width-76);
    CGFloat subtitle = MIN(35,ceil([self.detailTextLabel sizeThatFits:CGSizeMake(width,36)].height));
    CGFloat y = floor((height-25-subtitle)/2);
    self.textLabel.frame = CGRectMake(68,y,width,21);
    self.detailTextLabel.frame = CGRectMake(68,y+25,width,subtitle);
}
@end

@interface SettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) AppSettingsDataController* app_settings_controller;
@property(nonatomic, retain) UITableView* content_table_view;
@property(nonatomic) BOOL checkingVersion;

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
    [sheet addAction:[UIAlertAction actionWithTitle:@"Повторить неудачные загрузки" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [LoadableImageView retryFailedImages];
    }]];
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
    const NSInteger rows[] = {1, 4, 2, 3};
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
    if (!cell) cell = [[AXSettingsRow alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"settings"];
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
        cell.detailTextLabel.text = @[@"Новые серии в списке «Смотрю»",@"Качество, скорость и переход к следующей серии",@"Тема и вид списков",@"Загрузка изображений и кэш"][index.row];
        if (!index.row && [AXEpisodeInbox unreadCount] > 0)
            cell.detailTextLabel.text = [NSString stringWithFormat:@"Новые серии · %ld непрочитанных",(long)[AXEpisodeInbox unreadCount]];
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
        if (index.row == 2) {
            icon = @"arrow.down.circle.fill";
            cell.textLabel.text = @"Проверить обновления";
            cell.detailTextLabel.text = self.checkingVersion ? @"Проверяем…" : [NSString stringWithFormat:@"Бета %@ · GitHub Releases",NSBundle.mainBundle.infoDictionary[@"AXBetaVersion"] ?: @"—"];
        } else if (index.row == 1) {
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
        if (index.row == 0) [self.navigationController pushViewController:[[AXEpisodeInbox alloc] initWithStyle:UITableViewStyleInsetGrouped] animated:YES];
        if (index.row == 1) [self.navigationController pushViewController:[PlaybackSettingsController new] animated:YES];
        if (index.row == 2) [self onAppearanceSelected];
        if (index.row == 3) [self imageDiagnostics];
    } else if (index.section == 2 && index.row == 1) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Сервер постеров" message:@"Если постер не открылся, автоматический режим попробует второй сервер. На три минуты приоритет получит сработавший адрес." preferredStyle:UIAlertControllerStyleAlert];
        NSArray *names = @[@"Автоматически",@"Исходный сервер",@"static.anixart.tv"];
        for (NSInteger i=0;i<3;i++) {
            [sheet addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                [NSUserDefaults.standardUserDefaults setInteger:i forKey:@"images.posterMode"];
                [LoadableImageView clearImageCache];
                [LoadableImageView retryFailedImages];
                [table reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:sheet animated:YES completion:nil];
    } else if (index.section == 3) {
        if (index.row == 0) [self onProfileSelected];
        else if (index.row == 1) [self onPrivacyAndSectitySelected];
        else [self checkBetaVersion];
    }
}
-(void)checkBetaVersion {
    if (_checkingVersion) return;
    self.checkingVersion = YES;
    [self.content_table_view reloadData];
    NSString *current = NSBundle.mainBundle.infoDictionary[@"AXBetaVersion"];
    NSURL *url = [NSURL URLWithString:@"https://api.github.com/repos/cvrsxd-eng/anixart-ios/releases?per_page=30"];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12];
    [request setValue:@"anixart-ios" forHTTPHeaderField:@"User-Agent"];
    __weak SettingsViewController *weakSelf = self;
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        id json = data && !error ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSString *latest = nil;
        NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:@"^v?([0-9]+[.][0-9]+(?:[.][0-9]+)?)(?:-beta)?$" options:0 error:nil];
        if ([json isKindOfClass:NSArray.class]) for (id row in json) {
            if (![row isKindOfClass:NSDictionary.class] || [row[@"draft"] boolValue]) continue;
            NSString *tag = row[@"tag_name"];
            if (![tag isKindOfClass:NSString.class]) continue;
            NSTextCheckingResult *match = [pattern firstMatchInString:tag options:0 range:NSMakeRange(0,tag.length)];
            if (!match) continue;
            NSString *version = [tag substringWithRange:[match rangeAtIndex:1]];
            if (!latest || [latest compare:version options:NSNumericSearch] == NSOrderedAscending) latest = version;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            SettingsViewController *owner = weakSelf;
            owner.checkingVersion = NO;
            [owner.content_table_view reloadData];
            if (!owner.viewIfLoaded.window || owner.presentedViewController) return;
            NSString *title = @"Проверка недоступна";
            NSString *message = @"Откройте список версий или повторите позже.";
            if (latest && current) {
                title = [latest compare:current options:NSNumericSearch] == NSOrderedDescending ? @"Доступно обновление" : @"Новых версий нет";
                message = [NSString stringWithFormat:@"На устройстве %@ · На GitHub %@",current,latest];
            }
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
            [sheet addAction:[UIAlertAction actionWithTitle:@"Все версии" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://github.com/cvrsxd-eng/anixart-ios/releases"] options:@{} completionHandler:nil];
            }]];
            [sheet addAction:[UIAlertAction actionWithTitle:@"Закрыть" style:UIAlertActionStyleCancel handler:nil]];
            [owner presentViewController:sheet animated:YES completion:nil];
        });
    }] resume];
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
