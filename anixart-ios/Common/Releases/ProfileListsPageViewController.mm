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
        NSInteger loaded = [owner.provider getItemsCount];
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
