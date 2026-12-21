//
//  ProfilesTableViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 12.06.2025.
//

#import <Foundation/Foundation.h>
#import "ProfileListsPageViewController.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "SegmentedPageViewController.h"
#import "AppDataController.h"
#import "ReleasesViewController.h"
#import "ReleasesHistoryTableViewController.h"
#import "CollectionsCollectionViewController.h"

#import "ReleaseViewController.h"

static NSString *AXEpisodeKey(NSString *suffix) {
    auto uid = [[AppDataController sharedInstance] getMyProfileID];
    return [NSString stringWithFormat:@"episodes.%lld.%@",static_cast<int64_t>(uid),suffix];
}
static NSArray<NSDictionary*> *AXEpisodeEvents(void) {
    return [NSUserDefaults.standardUserDefaults arrayForKey:AXEpisodeKey(@"events")] ?: @[];
}
static NSInteger AXUnreadCount(void) {
    NSInteger count = 0;
    for (NSDictionary *entry in AXEpisodeEvents()) if (![entry[@"read"] boolValue]) ++count;
    return count;
}
static void AXMarkEpisodes(NSNumber *rid) {
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *entry in AXEpisodeEvents()) {
        NSMutableDictionary *copy = [entry mutableCopy];
        if (!rid || [entry[@"id"] isEqual:rid]) copy[@"read"] = @YES;
        [result addObject:copy];
    }
    [NSUserDefaults.standardUserDefaults setObject:result forKey:AXEpisodeKey(@"events")];
}
static void AXRecordEpisodes(const std::vector<anixart::Release::Ptr>& releases) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *key = AXEpisodeKey(@"counts");
    NSMutableDictionary *counts = [[defaults dictionaryForKey:key] mutableCopy] ?: [NSMutableDictionary dictionary];
    NSMutableArray *events = [AXEpisodeEvents() mutableCopy];
    for (const auto& release : releases) {
        if (!release || release->episodes_released < 0) continue;
        NSNumber *rid = @(static_cast<int64_t>(release->id));
        NSString *identifier = rid.stringValue;
        NSNumber *previous = counts[identifier];
        int current = release->episodes_released;
        if (previous && current <= previous.intValue) continue;
        counts[identifier] = @(current);
        if (!previous) continue;
        [events insertObject:@{@"id":rid,@"count":@(current),@"read":@NO,@"date":NSDate.date,
            @"title":TO_NSSTRING(release->title_ru) ?: @"Релиз"} atIndex:0];
    }
    if (events.count > 100) [events removeObjectsInRange:NSMakeRange(100,events.count-100)];
    [defaults setObject:events forKey:AXEpisodeKey(@"events")];
    [defaults setObject:counts forKey:key];
}
@implementation AXEpisodeInbox {
    NSArray<NSDictionary*> *_entries;
    BOOL _busy;
    UIButton *_footer;
}
+(NSInteger)unreadCount { return AXUnreadCount(); }
-(void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Новые серии";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Прочитать все" style:UIBarButtonItemStylePlain target:self action:@selector(markAll)];
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(checkEpisodes) forControlEvents:UIControlEventValueChanged];
    _footer = [UIButton buttonWithType:UIButtonTypeSystem];
    _footer.frame = CGRectMake(0,0,self.view.bounds.size.width,60);
    [_footer addTarget:self action:@selector(checkEpisodes) forControlEvents:UIControlEventTouchUpInside];
    self.tableView.tableFooterView = _footer;
    [self reloadEntries];
    [self checkEpisodes];
}
-(void)reloadEntries {
    _entries = AXEpisodeEvents();
    self.navigationItem.rightBarButtonItem.enabled = AXUnreadCount() > 0;
    [self.tableView reloadData];
}
-(void)checkEpisodes {
    if (_busy) return;
    _busy = YES;
    _footer.enabled = NO;
    [_footer setTitle:@"Проверяем список «Смотрю»…" forState:UIControlStateNormal];
    const auto uid = [[AppDataController sharedInstance] getMyProfileID];
    __block std::vector<anixart::Release::Ptr> all;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        using namespace anixart;
        auto pages = api->releases().profile_list(uid,Profile::ListStatus::Watching,Profile::ListSort::Ascending,0);
        if (!pages) return YES;
        auto rows = pages->get();
        while (!rows.empty()) {
            size_t previous = all.size();
            for (auto release : rows) if (release) all.push_back(release);
            if (pages->is_end() || previous == all.size() || all.size() >= 1000) break;
            rows = pages->next();
        }
        return NO;
    } completion:^(BOOL failed) {
        self->_busy = NO;
        self->_footer.enabled = YES;
        [self.refreshControl endRefreshing];
        if (!failed && static_cast<int64_t>(uid) == static_cast<int64_t>([[AppDataController sharedInstance] getMyProfileID])) {
            AXRecordEpisodes(all);
            [self reloadEntries];
        }
        [self->_footer setTitle:failed ? @"Не удалось проверить · Повторить" : @"Проверить ещё раз" forState:UIControlStateNormal];
    }];
}
-(void)markAll {
    AXMarkEpisodes(nil);
    [self reloadEntries];
}
-(NSString*)tableView:(UITableView*)table titleForHeaderInSection:(NSInteger)section {
    return _entries.count ? @"Обновления списка «Смотрю»" : @"Пока нет обновлений. Первая проверка запоминает число серий. Следующие покажут новые выпуски.";
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return _entries.count; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSDictionary *entry = _entries[path.row];
    cell.textLabel.text = entry[@"title"];
    cell.textLabel.numberOfLines = 2;
    NSString *date = [NSDateFormatter localizedStringFromDate:entry[@"date"] dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"Вышло серий %@ · %@",entry[@"count"],date];
    cell.imageView.image = [UIImage systemImageNamed:[entry[@"read"] boolValue] ? @"bell" : @"bell.badge.fill"];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)path {
    NSNumber *rid = _entries[path.row][@"id"];
    AXMarkEpisodes(rid);
    [self reloadEntries];
    [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:anixart::ReleaseID(rid.longLongValue)] animated:YES];
}
@end

@interface SortedBookmarkList : UIViewController {
    anixart::ProfileID _owner;
    anixart::Profile::ListStatus _status;
    anixart::Profile::ListSort _sort;
}
@property(nonatomic, strong) ReleasesPageableDataProvider *provider;
@property(nonatomic, strong) UIButton *sortButton;
@property(nonatomic, strong) UIButton *randomButton;
@property(nonatomic, strong) UILabel *counter;
-(instancetype)initWithOwner:(anixart::ProfileID)owner status:(anixart::Profile::ListStatus)status;
@end

@implementation SortedBookmarkList
-(instancetype)initWithOwner:(anixart::ProfileID)owner status:(anixart::Profile::ListStatus)status {
    self = [super init];
    if (!self) return nil;
    _owner = owner;
    _status = status;
    NSInteger saved = [NSUserDefaults.standardUserDefaults integerForKey:[self sortKey]];
    _sort = saved >= 1 && saved <= 6 ? static_cast<anixart::Profile::ListSort>(saved) : anixart::Profile::ListSort::Ascending;
    return self;
}
-(NSString*)sortKey {
    return [NSString stringWithFormat:@"bookmarks.order.%d",(int)_status];
}
-(anixart::Pageable<anixart::Release>::UPtr)pagesForOrder {
    auto *api = [[LibanixartApi sharedInstance] getApi];
    return api->releases().profile_list(_owner, _status, _sort, 0);
}
-(void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    _counter = [UILabel new];
    _counter.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    _counter.textColor = [AppColorProvider textSecondaryColor];
    _counter.adjustsFontSizeToFitWidth = YES;
    _sortButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _sortButton.showsMenuAsPrimaryAction = YES;
    _sortButton.contentEdgeInsets = UIEdgeInsetsMake(0,12,0,12);
    _sortButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    _sortButton.titleLabel.adjustsFontSizeToFitWidth = YES;
    _randomButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_randomButton setImage:[UIImage systemImageNamed:@"shuffle"] forState:UIControlStateNormal];
    _randomButton.accessibilityLabel = @"Случайный релиз среди загруженных";
    _randomButton.enabled = NO;
    [_randomButton addTarget:self action:@selector(openRandom) forControlEvents:UIControlEventTouchUpInside];
    for (UIButton *button in @[_randomButton,_sortButton]) {
        button.backgroundColor = [AppColorProvider foregroundColor1];
        button.tintColor = [AppColorProvider textSecondaryColor];
        button.layer.cornerRadius = 20;
    }
    [_randomButton.widthAnchor constraintEqualToConstant:48].active = YES;
    [_counter setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *controls = [[UIStackView alloc] initWithArrangedSubviews:@[_counter,_sortButton,_randomButton]];
    controls.spacing = 8;
    [self.view addSubview:controls];
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    [self buildMenu];
    _provider = [[ReleasesPageableDataProvider alloc] initWithPages:[self pagesForOrder]];
    __weak SortedBookmarkList *weakSelf = self;
    _provider.emptyHint = @"В этом списке пока нет релизов.";
    _provider.countChanged = ^(NSInteger total) {
        SortedBookmarkList *owner = weakSelf;
        if (!owner) return;
        NSInteger loaded = [owner.provider getItemsCount];
        if (owner->_status == anixart::Profile::ListStatus::Watching &&
            static_cast<int64_t>(owner->_owner) == static_cast<int64_t>([[AppDataController sharedInstance] getMyProfileID])) {
            std::vector<anixart::Release::Ptr> releases;
            for (NSInteger i=0;i<loaded;++i) releases.push_back([owner.provider getReleaseAtIndex:i]);
            AXRecordEpisodes(releases);
        }
        owner.counter.text = total >= loaded ? [NSString stringWithFormat:@"%ld всего",(long)total] : [NSString stringWithFormat:@"%ld загружено",(long)loaded];
        owner.randomButton.enabled = loaded > 0;
    };
    ReleasesViewController *list = [[ReleasesViewController alloc] initWithReleasesPageableDataProvider:_provider];
    [self addChildViewController:list];
    [self.view addSubview:list.view];
    list.view.translatesAutoresizingMaskIntoConstraints = NO;
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [controls.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [controls.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [controls.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [controls.heightAnchor constraintEqualToConstant:40],
        [list.view.topAnchor constraintEqualToAnchor:controls.bottomAnchor constant:4],
        [list.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [list.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [list.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    [list didMoveToParentViewController:self];
}
-(void)buildMenu {
    NSArray *names = @[@"По добавлению ↓",@"По добавлению ↑",@"По выходу ↓",@"По выходу ↑",@"Название Я–А",@"Название А–Я"];
    NSMutableArray *actions = [NSMutableArray array];
    __weak SortedBookmarkList *weakSelf = self;
    for (NSInteger i=1;i<=6;++i) {
        UIAction *action = [UIAction actionWithTitle:names[i-1] image:nil identifier:nil handler:^(UIAction *item) {
            SortedBookmarkList *list = weakSelf;
            if (!list || (int)list->_sort == i) return;
            list->_sort = static_cast<anixart::Profile::ListSort>(i);
            [NSUserDefaults.standardUserDefaults setInteger:i forKey:list.sortKey];
            [list buildMenu];
            list.randomButton.enabled = NO;
            [list.provider setPages:[list pagesForOrder]];
        }];
        if ((int)_sort == i) action.state = UIMenuElementStateOn;
        [actions addObject:action];
    }
    [_sortButton setTitle:names[(int)_sort-1] forState:UIControlStateNormal];
    _sortButton.menu = [UIMenu menuWithChildren:actions];
}
-(void)openRandom {
    NSUInteger count = [_provider getItemsCount];
    if (!count) return;
    auto release = [_provider getReleaseAtIndex:arc4random_uniform((uint32_t)count)];
    if (release) [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:release->id] animated:YES];
}
@end

@interface ReleasesHistoryViewController : ReleasesViewController

@end


@interface ProfileListsPageViewController () {
    anixart::Profile::ListSort _lists_sort;
    anixart::ProfileID _profile_id;
}
@property(nonatomic) BOOL is_my_profile;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) SegmentedPageViewController* page_view_controller;

@end

@implementation ReleasesHistoryViewController

-(UIViewController<PageableDataProviderDelegate>*)getTableViewControllerWithDataProvider:(ReleasesPageableDataProvider*)data_provider {
    return [[ReleasesHistoryTableViewController alloc] initWithTableView:[UITableView new] releasesPageableDataProvider:data_provider];
}

@end

@implementation ProfileListsPageViewController

-(instancetype)initWithMyProfileID {
    return [self initWithProfileID:[[AppDataController sharedInstance] getMyProfileID]];
}
-(instancetype)initWithProfileID:(anixart::ProfileID)profile_id {
    self = [super init];
    
    _profile_id = profile_id;
    _lists_sort = anixart::Profile::ListSort::Ascending;
    _is_my_profile = profile_id == [[AppDataController sharedInstance] getMyProfileID];
    _api_proxy = [LibanixartApi sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
}

-(void)setup {
    _page_view_controller = [SegmentedPageViewController new];
    [_page_view_controller setPageViewControllers:[self getProfileListsViewControllers]];
    [_page_view_controller setSegmentTitles:[self getProfileListsNames]];
    [self addChildViewController:_page_view_controller];
    
    [self.view addSubview:_page_view_controller.view];
    
    _page_view_controller.view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_page_view_controller.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_page_view_controller.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_page_view_controller.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_page_view_controller.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    [_page_view_controller didMoveToParentViewController:self];
}

-(UIViewController*)searchCurrentList:(NSString*)query {
    if (!_is_my_profile || !query.length) return nil;
    NSInteger index = _page_view_controller.current_page_index;
    NSArray<NSString*>* names = [self getProfileListsNames];
    if (index < 0 || index >= names.count) return nil;
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    auto&& search = _api_proxy.api->search();
    UIViewController* results;
    using Status = anixart::Profile::ListStatus;
    // Keep the order aligned with getProfileListsViewControllers.
    static constexpr Status statuses[] = {
        Status::Watching, Status::Plan, Status::Watched, Status::HoldOn, Status::Dropped
    };
    switch (index) {
        case 0:
            results = [[CollectionsCollectionViewController alloc]
                initWithPages:search.favorite_collection_search(request, 0)
                axis:UICollectionViewScrollDirectionVertical];
            break;
        case 1:
            results = [[ReleasesViewController alloc] initWithPages:search.history_search(request, 0)];
            break;
        case 2:
            results = [[ReleasesViewController alloc] initWithPages:search.favorite_search(request, 0)];
            break;
        default:
            if (index - 3 >= sizeof(statuses) / sizeof(statuses[0])) return nil;
            results = [[ReleasesViewController alloc]
                initWithPages:search.profile_list_search(statuses[index - 3], request, 0)];
    }
    results.title = [NSString stringWithFormat:@"%@ · %@", names[index], query];
    return results;
}
-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}

-(NSArray<UIViewController*>*)getProfileListsViewControllers {
    using Status = anixart::Profile::ListStatus;
    NSMutableArray *view_controllers = [NSMutableArray array];
    for (Status status : {Status::Watching, Status::Plan, Status::Watched, Status::HoldOn, Status::Dropped}) {
        [view_controllers addObject:[[SortedBookmarkList alloc] initWithOwner:_profile_id status:status]];
    }
    if (_is_my_profile) {
        ReleasesPageableDataProvider *favorites = [[ReleasesPageableDataProvider alloc] initWithPages:_api_proxy.api->releases().profile_favorites(_profile_id, _lists_sort, 0, 0)];
        favorites.emptyHint = @"Добавляй понравившиеся аниме в избранное, чтобы не потерять";
        [view_controllers insertObject:[[ReleasesViewController alloc] initWithReleasesPageableDataProvider:favorites] atIndex:0];
        [view_controllers insertObject:[[ReleasesHistoryTableViewController alloc] initWithTableView:[UITableView new] pages:_api_proxy.api->releases().get_history(0)] atIndex:0];
        [view_controllers insertObject:[[CollectionsCollectionViewController alloc] initWithPages:_api_proxy.api->collections().my_favorite_collections(0) axis:UICollectionViewScrollDirectionVertical] atIndex:0];
    }
    return view_controllers;
}

-(NSArray<NSString*>*)getProfileListsNames {
    NSMutableArray* lists_names = [NSMutableArray arrayWithArray:@[
        NSLocalizedString(@"app.profile.list_status.watching", ""),
        NSLocalizedString(@"app.profile.list_status.plan", ""),
        NSLocalizedString(@"app.profile.list_status.watched", ""),
        NSLocalizedString(@"app.profile.list_status.holdon", ""),
        NSLocalizedString(@"app.profile.list_status.dropped", "")
    ]];
    if (_is_my_profile) {
        [lists_names insertObject:NSLocalizedString(@"app.profile.lists.favorite", "") atIndex:0];
        [lists_names insertObject:NSLocalizedString(@"app.profile.lists.history", "") atIndex:0];
        [lists_names insertObject:NSLocalizedString(@"app.profile.lists.collections", "") atIndex:0];
    }
    return lists_names;
}

//-(NSInteger)getPageCount {
//    return 0;
//}
//-(UIViewController*)getViewControllerForPageAtIndex:(NSInteger)index {
//
//}

@end
