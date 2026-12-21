//
//  MainTabBarControllermm.m
//  iOSAnixart
//
//  Created by Toilettrauma on 28.08.2024.
//

#import <Foundation/Foundation.h>
#import "MainTabBarController.h"
#import "FeedViewController.h"
#import "MainViewController.h"
#import "DiscoverViewController.h"
#import "ProfileListsPageViewController.h"
#import "ProfileViewController.h"
#import "AppColor.h"
#import "SearchViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppDataController.h"
#import "FilterViewController.h"
#import "ProfileViewController.h"
#import "SettingsViewController.h"
#import "ReleasesViewController.h"
#import "ProfilesTableViewController.h"

@interface ReleasesSearchController : UIViewController <SearchViewControllerDataSource, SearchViewControllerDelegate, ReleasesSearchHistoryTableViewControllerDelegate>
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) SearchViewController* search_view_controller;
@property(nonatomic, retain) ReleasesViewController* view_controller;

-(instancetype)initWithQuery:(NSString*)query;

-(void)setQuery:(NSString*)query;
@end

@interface ProfilesSearchController : NSObject <SearchViewControllerDataSource, SearchViewControllerDelegate>
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) SearchViewController* search_view_controller;
@property(nonatomic, retain) ProfilesTableViewController* view_controller;

-(instancetype)initWithQuery:(NSString*)query;

-(void)setQuery:(NSString*)query;
@end

@interface MainTabBarController ()
@property(nonatomic, strong) SearchViewController *search_tab;
@property(nonatomic, strong) ReleasesSearchController *tab_results;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, retain) SearchViewController* main_search_view_controller;
@property(nonatomic, retain) SearchViewController* discover_search_view_controller;
@property(nonatomic, retain) SearchViewController* bookmarks_search_view_controller;
@property(nonatomic, retain) SearchViewController* profile_search_view_controller;
@property(nonatomic, retain) UIBarButtonItem* main_filter_bar_button;
@property(nonatomic, retain) UIBarButtonItem* discover_filter_bar_button;
@property(nonatomic, weak) UINavigationController* current_history_responder_nav_controller;
@property(nonatomic, weak) SearchViewController* current_history_responder_search_view_controller;

@property(nonatomic, retain) ReleasesSearchController* main_releases_search_controller;
@property(nonatomic, retain) ReleasesSearchController* discover_releases_search_controller;
@property(nonatomic, retain) ProfilesSearchController* profiles_search_controller;
@end

@implementation ReleasesSearchController

-(instancetype)initWithQuery:(NSString*)query {
    self = [super init];
    
    _app_data_controller = [AppDataController sharedInstance];
    _api_proxy = [LibanixartApi sharedInstance];
    [self setQuery:query];
    
    return self;
}

-(void)setQuery:(NSString *)query {
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    anixart::ReleaseSearchPages::UPtr pages = _api_proxy.api->search().release_search(request, 0);
    
    _view_controller = [[ReleasesViewController alloc] initWithPages:std::move(pages)];
    
    _search_view_controller = [[SearchViewController alloc] initWithContentViewController:_view_controller];
    _search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", "");
    [_search_view_controller setSearchText:query];
    _search_view_controller.data_source = self;
    _search_view_controller.delegate = self;
}

-(UIViewController*)inlineViewControllerForSearchViewController:(SearchViewController*)search_view_controller {
    ReleasesSearchHistoryTableViewController* view_controller = [ReleasesSearchHistoryTableViewController new];
    view_controller.delegate = self;
    return view_controller;
}
-(void)searchViewController:(SearchViewController*)search_view_controller didSearchWithQuery:(NSString*)query {
    [_app_data_controller addSearchHistoryItem:query];
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    anixart::ReleaseSearchPages::UPtr pages = _api_proxy.api->search().release_search(request, 0);
        
    [_view_controller setPages:std::move(pages)];
}
-(void)releasesSearchHistoryTableViewController:(ReleasesHistoryTableViewController*)history_table_view_controller didSelectHistoryItem:(NSString*)item_name {
    [_search_view_controller setSearchText:item_name];
    [_search_view_controller endSearching];
    
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(item_name);
    anixart::ReleaseSearchPages::UPtr pages = _api_proxy.api->search().release_search(request, 0);
    
    [_view_controller setPages:std::move(pages)];
}

@end

@implementation ProfilesSearchController

-(instancetype)initWithQuery:(NSString*)query {
    self = [super init];
    
    _app_data_controller = [AppDataController sharedInstance];
    _api_proxy = [LibanixartApi sharedInstance];
    [self setQuery:query];
    
    return self;
}

-(void)setQuery:(NSString *)query {
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    anixart::ProfileSearchPages::UPtr pages = _api_proxy.api->search().profile_search(request, 0);
    
    _view_controller = [[ProfilesTableViewController alloc] initWithTableView:[UITableView new] pages:std::move(pages)];
    
    _search_view_controller = [[SearchViewController alloc] initWithContentViewController:_view_controller];
    _search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.profile.search.placeholder", "");
    [_search_view_controller setSearchText:query];
    _search_view_controller.data_source = self;
    _search_view_controller.delegate = self;
}

-(UIViewController*)inlineViewControllerForSearchViewController:(SearchViewController*)search_view_controller {
    return nil;
}
-(void)searchViewController:(SearchViewController*)search_view_controller didSearchWithQuery:(NSString*)query {
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);

    [_view_controller setPages:_api_proxy.api->search().profile_search(request, 0)];
}

@end

@implementation MainTabBarController

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _app_data_controller = [AppDataController sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupTabs];
    [self setupLayout];
}
-(void)setup {
    __weak MainTabBarController *weakSelf = self;
    _main_filter_bar_button = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:@"slider.horizontal.3"] identifier:nil handler:^(UIAction* action) {
        [weakSelf onMainFilterBarButtonPressed];
    }]];
    _discover_filter_bar_button = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:@"slider.horizontal.3"] identifier:nil handler:^(UIAction* action) {
        [weakSelf onDiscoverFilterBarButtonPressed];
    }]];
}
-(void)setupTabs {
    _main_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[MainViewController new]];
    _main_search_view_controller.data_source = self;
    _main_search_view_controller.delegate = self;
    _main_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", "");
    _main_search_view_controller.right_bar_button = _main_filter_bar_button;
    
    _discover_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[DiscoverViewController new]];
    _discover_search_view_controller.data_source = self;
    _discover_search_view_controller.delegate = self;
    _discover_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", "");
    _discover_search_view_controller.right_bar_button = _discover_filter_bar_button;
    
    _bookmarks_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[[ProfileListsPageViewController alloc] initWithMyProfileID]];
    _bookmarks_search_view_controller.data_source = self;
    _bookmarks_search_view_controller.delegate = self;
    _bookmarks_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.bookmarks.search_bar.placeholder", "");
    
    _main_search_view_controller.compactHeader = YES;
    _discover_search_view_controller.compactHeader = YES;
    _bookmarks_search_view_controller.compactHeader = YES;
    _profile_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[[ProfileViewController alloc] initWithMyProfile]];
    _profile_search_view_controller.data_source = self;
    _profile_search_view_controller.delegate = self;
    _profile_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.profile.search.placeholder", "");
    _profile_search_view_controller.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"gear"] style:UIBarButtonItemStylePlain target:self action:@selector(onSettingsBarButtonPressed:)];
    
    _main_nav_controller = [[UINavigationController alloc] initWithRootViewController:_main_search_view_controller];
    _discover_nav_controller = [[UINavigationController alloc] initWithRootViewController:_discover_search_view_controller];
    _bookmarks_nav_controller = [[UINavigationController alloc] initWithRootViewController:_bookmarks_search_view_controller];
    _profile_nav_controller = [[UINavigationController alloc] initWithRootViewController:_profile_search_view_controller];
    
    _profile_search_view_controller.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeProfile)];

    FeedViewController *feed = [[FeedViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *feedNav = [[UINavigationController alloc] initWithRootViewController:feed];
    ReleasesSearchHistoryTableViewController *history = [ReleasesSearchHistoryTableViewController new];
    history.delegate = self;
    _search_tab = [[SearchViewController alloc] initWithContentViewController:history];
    _search_tab.delegate = self;
    _search_tab.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", @"");
    _search_tab.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithImage:[UIImage systemImageNamed:@"slider.horizontal.3"] style:UIBarButtonItemStylePlain
        target:self action:@selector(openSearchFilters)];
    _search_tab.right_bar_button = _search_tab.navigationItem.rightBarButtonItem;
    UINavigationController *searchNav = [[UINavigationController alloc] initWithRootViewController:_search_tab];

    NSArray<UINavigationController*> *tabs = @[_main_nav_controller, _discover_nav_controller,
        _bookmarks_nav_controller, feedNav, searchNav];
    NSArray *titles = @[NSLocalizedString(@"app.main_tab_bar.main_tab.title", @""),
        NSLocalizedString(@"app.main_tab_bar.discover_tab.title", @""),
        NSLocalizedString(@"app.main_tab_bar.bookmarks_tab.title", @""),
        NSLocalizedString(@"anixart.feed", @""), NSLocalizedString(@"anixart.search", @"")];
    NSArray *icons = @[@"NavHome", @"NavDiscover", @"NavBookmarks", @"NavFeed", @"NavSearch"];
    for (NSUInteger i = 0; i < tabs.count; i++) {
        NSString *icon = icons[i];
        UIImage *normal = [UIImage imageNamed:icon];
        UIImage *selected = i == 4 ? normal : [UIImage imageNamed:[icon stringByAppendingString:@"Filled"]];
        tabs[i].tabBarItem = [[UITabBarItem alloc] initWithTitle:titles[i] image:normal selectedImage:selected];
        UIBarButtonItem *profile = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"person.crop.circle"]
            style:UIBarButtonItemStylePlain target:self action:@selector(openProfile)];
        profile.accessibilityLabel = NSLocalizedString(@"anixart.profile", @"");
        UIViewController *root = tabs[i].topViewController;
        if (i < 4) {
            UIImageView *logo = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"BrandMark"]];
            logo.layer.cornerRadius = 12;
            logo.clipsToBounds = YES;
            logo.accessibilityLabel = @"Anixart";
            root.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:logo];
            UIBarButtonItem *settings = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"gearshape"]
                style:UIBarButtonItemStylePlain target:self action:@selector(openSettings)];
            settings.accessibilityLabel = @"Настройки";
            if (i < 3) {
                UIBarButtonItem *search = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSearch
                    target:root action:@selector(beginSearching)];
                root.navigationItem.rightBarButtonItems = @[profile,search,settings];
            } else {
                root.navigationItem.rightBarButtonItems = @[profile,settings];
            }
        } else {
            root.navigationItem.leftBarButtonItem = profile;
        }
    }
    [self setViewControllers:tabs];
}

-(void)openSettings {
    UINavigationController *nav = (UINavigationController*)self.selectedViewController;
    [nav pushViewController:[SettingsViewController new] animated:YES];
}
-(void)openProfile {
    [self.view endEditing:YES];
    [self presentViewController:_profile_nav_controller animated:YES completion:nil];
}
-(void)closeProfile {
    [_profile_nav_controller dismissViewControllerAnimated:YES completion:nil];
}
-(void)openSearchFilters {
    [_search_tab endSearching];
    [_search_tab.navigationController pushViewController:[FilterViewController new] animated:YES];
}
-(void)showSearchResults:(NSString*)query {
    [_search_tab endSearching];
    [_search_tab setSearchText:@""];
    _tab_results = [[ReleasesSearchController alloc] initWithQuery:query];
    [_search_tab.navigationController pushViewController:_tab_results.search_view_controller animated:YES];
}

-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    UITabBarAppearance* bar = [UITabBarAppearance new];
    [bar configureWithOpaqueBackground];
    bar.backgroundColor = [AppColorProvider navigationSurface];
    UIColor* active = [AppColorProvider navigationActive];
    UIColor* inactive = [AppColorProvider navigationInactive];
    for (UITabBarItemAppearance* item in @[bar.stackedLayoutAppearance, bar.inlineLayoutAppearance, bar.compactInlineLayoutAppearance]) {
        item.normal.iconColor = inactive;
        item.selected.iconColor = active;
        item.normal.titleTextAttributes = @{NSForegroundColorAttributeName: inactive};
        item.selected.titleTextAttributes = @{NSForegroundColorAttributeName: active,
                                              NSFontAttributeName: [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold]};
    }
    self.tabBar.standardAppearance = bar;
    if (@available(iOS 15.0, *)) self.tabBar.scrollEdgeAppearance = bar;
    self.tabBar.tintColor = active;
    self.tabBar.unselectedItemTintColor = inactive;
    for (UINavigationController* nav in self.viewControllers) {
        nav.navigationBar.tintColor = [AppColorProvider primaryColor];
    }
}

-(UIViewController*)inlineViewControllerForSearchViewController:(SearchViewController*)search_view_controller {
    if (search_view_controller == _main_search_view_controller) {
        _current_history_responder_nav_controller = _main_nav_controller;
        _current_history_responder_search_view_controller = _main_search_view_controller;
        ReleasesSearchHistoryTableViewController* view_controller = [ReleasesSearchHistoryTableViewController new];
        view_controller.delegate = self;
        return view_controller;
    }
    if (search_view_controller == _discover_search_view_controller) {
        _current_history_responder_nav_controller = _discover_nav_controller;
        _current_history_responder_search_view_controller = _discover_search_view_controller;
        ReleasesSearchHistoryTableViewController* view_controller = [ReleasesSearchHistoryTableViewController new];
        view_controller.delegate = self;
        return view_controller;
    }
    if (search_view_controller == _bookmarks_search_view_controller) {
        return nil;
    }
    if (search_view_controller == _profile_search_view_controller) {
        return nil;
    }
    return nil;
}
-(void)searchViewController:(SearchViewController*)search_view_controller didSearchWithQuery:(NSString*)query {
    if (search_view_controller == _search_tab) {
        [_app_data_controller addSearchHistoryItem:query];
        [self showSearchResults:query];
        return;
    }
    [search_view_controller setSearchText:@""];
    if (search_view_controller == _main_search_view_controller) {
        [_app_data_controller addSearchHistoryItem:query];
        
        // TODO: change
        if (!_main_releases_search_controller) {
            _main_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:query];
        } else {
            [_main_releases_search_controller setQuery:query];
        }
        [search_view_controller.navigationController pushViewController:_main_releases_search_controller.search_view_controller animated:YES];
        return;
    }
    if (search_view_controller == _discover_search_view_controller) {
        [_app_data_controller addSearchHistoryItem:query];
        
        if (!_discover_releases_search_controller) {
            _discover_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:query];
        } else {
            [_discover_releases_search_controller setQuery:query];
        }
        [search_view_controller.navigationController pushViewController:_discover_releases_search_controller.search_view_controller animated:YES];
        return;
    }
    if (search_view_controller == _bookmarks_search_view_controller) {
        ProfileListsPageViewController* lists = (ProfileListsPageViewController*)search_view_controller.content_view_controller;
        UIViewController* results = [lists searchCurrentList:query];
        if (results) [search_view_controller.navigationController pushViewController:results animated:YES];
        return;
    }
    if (search_view_controller == _profile_search_view_controller) {
        if (!_profiles_search_controller) {
            _profiles_search_controller = [[ProfilesSearchController alloc] initWithQuery:query];
        } else {
            [_profiles_search_controller setQuery:query];
        }
        [search_view_controller.navigationController pushViewController:_profiles_search_controller.search_view_controller animated:YES];
        return;
    }
}
-(void)releasesSearchHistoryTableViewController:(ReleasesSearchHistoryTableViewController*)search_history_table_view_controller didSelectHistoryItem:(NSString*)item_name {
    if (search_history_table_view_controller == _search_tab.content_view_controller) {
        [self showSearchResults:item_name];
        return;
    }
    [_current_history_responder_search_view_controller setSearchText:@""];
    [_current_history_responder_search_view_controller endSearching];
    
    if (_current_history_responder_search_view_controller == _main_search_view_controller) {
        // TODO: change
        if (!_main_releases_search_controller) {
            _main_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:item_name];
        } else {
            [_main_releases_search_controller setQuery:item_name];
        }
        [_current_history_responder_search_view_controller.navigationController pushViewController:_main_releases_search_controller.search_view_controller animated:YES];
        return;
    }
    if (_current_history_responder_search_view_controller == _discover_search_view_controller) {
        // TODO: change
        if (!_discover_releases_search_controller) {
            _discover_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:item_name];
        } else {
            [_discover_releases_search_controller setQuery:item_name];
        }
        [_current_history_responder_search_view_controller.navigationController pushViewController:_discover_releases_search_controller.search_view_controller animated:YES];
        return;
    }
}
-(void)onMainFilterBarButtonPressed {
    [_main_search_view_controller endSearching];
    [_main_nav_controller pushViewController:[FilterViewController new] animated:YES];
}
-(void)onDiscoverFilterBarButtonPressed {
    [_discover_search_view_controller endSearching];
    [_discover_nav_controller pushViewController:[FilterViewController new] animated:YES];
}
-(IBAction)onSettingsBarButtonPressed:(id)sender {
    UINavigationController* nav_controller = _profile_nav_controller;
    [nav_controller pushViewController:[SettingsViewController new] animated:YES];
}

@end
