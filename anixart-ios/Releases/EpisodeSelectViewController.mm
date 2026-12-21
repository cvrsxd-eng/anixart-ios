#import "PlaybackChoices.h"
#import "EpisodeSelectViewController.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "PlayerViewController.h"
#import "LoadableView.h"
#include <algorithm>

@interface EpisodeSelectViewController () <LoadableViewDelegate, UISearchResultsUpdating> {
    BOOL _appeared, _reverse;
    UISegmentedControl *_filter;
    anixart::ReleaseID _releaseID;
    anixart::EpisodeTypeID _typeID;
    anixart::EpisodeSourceID _sourceID;
    std::vector<anixart::Episode::Ptr> _episodes;
    std::vector<size_t> _visible;
    NSString *_voice, *_source;
    UITableView *_table;
    LoadableView *_loading;
    UILabel *_empty;
    UISearchController *_search;
    BOOL _requesting;
    NSMutableSet<NSNumber*> *_pending;
}
@end

@implementation EpisodeSelectViewController
-(instancetype)initWithReleaseID:(anixart::ReleaseID)releaseID typeID:(anixart::EpisodeTypeID)typeID typeName:(NSString*)voice sourceID:(anixart::EpisodeSourceID)sourceID sourceName:(NSString*)source {
    self = [super init];
    if (!self) return nil;
    _releaseID = releaseID;
    _typeID = typeID;
    _sourceID = sourceID;
    _voice = [voice copy] ?: @"";
    _source = [source copy] ?: @"";
    _pending = [NSMutableSet set];
    return self;
}
-(void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    self.navigationItem.titleView = AXPlaybackTitle(@"Серии", self.releaseTitle);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.arrow.down"] style:UIBarButtonItemStylePlain target:self action:@selector(reverseOrder)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = @"Изменить порядок серий";
    _search = [[UISearchController alloc] initWithSearchResultsController:nil];
    _search.obscuresBackgroundDuringPresentation = NO;
    _search.searchResultsUpdater = self;
    _search.searchBar.placeholder = @"Поиск по сериям";
    self.navigationItem.searchController = _search;
    self.definesPresentationContext = YES;
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.backgroundColor = self.view.backgroundColor;
    _table.dataSource = self;
    _table.delegate = self;
    _table.rowHeight = 60;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0,0,320,112)];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16,6,288,34)];
    title.text = _voice;
    title.textColor = [AppColorProvider textColor];
    title.font = [UIFont systemFontOfSize:27 weight:UIFontWeightBold];
    UILabel *source = [[UILabel alloc] initWithFrame:CGRectMake(16,40,288,18)];
    source.text = _source;
    source.textColor = [AppColorProvider textSecondaryColor];
    source.font = [UIFont systemFontOfSize:14];
    _filter = [[UISegmentedControl alloc] initWithItems:@[@"Все",@"Не смотрел",@"Смотрел",@"Филлеры"]];
    _filter.apportionsSegmentWidthsByContent = YES;
    _filter.selectedSegmentIndex = 0;
    _filter.frame = CGRectMake(16,70,288,32);
    _filter.backgroundColor = [AppColorProvider foregroundColor1];
    _filter.selectedSegmentTintColor = [AppColorProvider selectionSurface];
    [_filter setTitleTextAttributes:@{NSForegroundColorAttributeName:[AppColorProvider textColor],NSFontAttributeName:[UIFont systemFontOfSize:12 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [_filter addTarget:self action:@selector(refreshRows) forControlEvents:UIControlEventValueChanged];
    for (UIView *part in @[title,source,_filter]) {
        part.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [header addSubview:part];
    }
    _table.tableHeaderView = header;
    _table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_table];
    _empty = [UILabel new];
    _empty.numberOfLines = 0;
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.textColor = [AppColorProvider textSecondaryColor];
    _loading = [LoadableView new];
    _loading.delegate = self;
    _loading.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_loading];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [_table.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [_table.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [_table.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [_loading.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [_loading.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [_loading.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:.9],
        [_loading.heightAnchor constraintEqualToConstant:160]
    ]];
    [self loadEpisodes];
}
-(void)viewWillDisappear:(BOOL)animated {
    _appeared = NO;
    [super viewWillDisappear:animated];
}

-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    _appeared = YES;
    [self refreshRows];
    [self continueIfNeeded];
}
-(void)didReloadForLoadableView:(LoadableView*)view { [self loadEpisodes]; }
-(void)loadEpisodes {
    if (_requesting) return;
    _requesting = YES;
    _loading.hidden = NO;
    [_loading startLoading];
    __block std::vector<anixart::Episode::Ptr> results;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        results = api->episodes().get_release_episodes(self->_releaseID,self->_typeID,self->_sourceID,anixart::Episode::Sort::FromLeast);
        results.erase(std::remove(results.begin(), results.end(), nullptr), results.end());
        return NO;
    } completion:^(BOOL failed) {
        self->_requesting = NO;
        [self->_loading endLoadingWithErrored:failed];
        self->_loading.hidden = !failed;
        if (failed) return;
        self->_episodes = std::move(results);
        [self updateSearchResultsForSearchController:self->_search];
        [self continueIfNeeded];
    }];
}
-(void)continueIfNeeded {
    if (!self.initialPosition || _requesting || !self.view.window || self.presentedViewController ||
        self.navigationController.topViewController != self || !_loading.hidden) return;
    if (!_appeared) return;
    int position = self.initialPosition.intValue;
    self.initialPosition = nil;
    for (size_t i=0;i<_episodes.size();++i) {
        if (_episodes[i]->position != position) continue;
        auto found = std::find(_visible.begin(),_visible.end(),i);
        if (found != _visible.end()) [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:(found-_visible.begin()) inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
        [self playIndex:i];
        return;
    }
    self.navigationItem.prompt = @"Сохранённая серия недоступна";
}
-(NSString*)nameAt:(size_t)index {
    NSString *name = TO_NSSTRING(_episodes[index]->name);
    return name.length ? name : [NSString stringWithFormat:@"Серия %lu",(unsigned long)index+1];
}
-(void)reverseOrder { _reverse = !_reverse; [self refreshRows]; }
-(void)refreshRows { [self updateSearchResultsForSearchController:_search]; }
-(void)updateSearchResultsForSearchController:(UISearchController*)search {
    NSString *query = [search.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    _visible.clear();
    for (size_t i=0;i<_episodes.size();++i) {
        NSInteger filter = _filter.selectedSegmentIndex;
        if ((filter == 1 && _episodes[i]->is_watched) || (filter == 2 && !_episodes[i]->is_watched) ||
            (filter == 3 && !_episodes[i]->is_filler)) continue;
        if (!query.length || [[self nameAt:i] localizedCaseInsensitiveContainsString:query]) _visible.push_back(i);
    }
    if (_reverse) std::reverse(_visible.begin(),_visible.end());
    _empty.text = _episodes.empty() ? @"Серий пока нет" : @"Серия не найдена";
    _table.backgroundView = _visible.empty() && _loading.hidden ? _empty : nil;
    [_table reloadData];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return _visible.size(); }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    AXChoiceCell *cell = [AXChoiceCell cellForTable:table];
    size_t i = _visible[path.row];
    auto ep = _episodes[i];
    double time = [PlayerViewController progressForRelease:_releaseID source:_sourceID position:ep->position];
    NSString *detail = time > 0 ? [@"Продолжить с " stringByAppendingString:[PlayerViewController timeString:time]] :
        (ep->is_watched ? @"Просмотрено" : @"Смотреть");
    [cell configure:@{@"name":[self nameAt:i],@"detail":detail,@"watched":@(ep->is_watched),@"filler":@(ep->is_filler)} active:time > 0];
    __weak EpisodeSelectViewController *owner = self;
    UIAction *toggle = [UIAction actionWithTitle:ep->is_watched ? @"Снять отметку" : @"Отметить просмотренной"
        image:[UIImage systemImageNamed:ep->is_watched ? @"eye.slash" : @"eye"] identifier:nil handler:^(UIAction *action) {
        [owner toggleIndex:i];
    }];
    cell.action.hidden = NO;
    cell.action.menu = [UIMenu menuWithTitle:@"" children:@[toggle]];
    return cell;
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (path.row >= _visible.size()) return;
    size_t index = _visible[path.row];
    if (_search.active) {
        [_search dismissViewControllerAnimated:YES completion:^{ [self playIndex:index]; }];
    } else [self playIndex:index];
}
-(void)playIndex:(NSInteger)index {
    if (self.presentedViewController || !self.view.window) return;
    PlayerViewController *player = [[PlayerViewController alloc] initWithRelease:_releaseID type:_typeID source:_sourceID
        title:self.releaseTitle typeName:_voice sourceName:_source episodes:_episodes index:index];
    if (player) [self presentViewController:player animated:YES completion:nil];
}
-(UISwipeActionsConfiguration*)tableView:(UITableView*)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath*)path {
    auto ep = _episodes[_visible[path.row]];
    NSNumber *key = @(ep->position);
    if ([_pending containsObject:key]) return nil;
    BOOL watched = !ep->is_watched;
    UIContextualAction *action = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:watched ? @"Просмотрено" : @"Не смотрел" handler:^(UIContextualAction *sender,UIView *view,void (^done)(BOOL)) {
        size_t index = std::find(self->_episodes.begin(),self->_episodes.end(),ep)-self->_episodes.begin();
        done(YES);
        [self toggleIndex:index];
    }];
    action.image = [UIImage systemImageNamed:watched ? @"eye" : @"eye.slash"];
    return [UISwipeActionsConfiguration configurationWithActions:@[action]];
}
-(void)toggleIndex:(size_t)index {
    if (index >= _episodes.size()) return;
    auto ep = _episodes[index];
    NSNumber *key = @(ep->position);
    if ([_pending containsObject:key]) return;
    BOOL watched = !ep->is_watched;
    [self->_pending addObject:key];
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        if (watched) api->episodes().add_watched_episode(self->_releaseID,self->_sourceID,ep->position);
        else api->episodes().remove_watched_episode(self->_releaseID,self->_sourceID,ep->position);
        return NO;
    } completion:^(BOOL failed) {
        [self->_pending removeObject:key];
        if (!failed) ep->is_watched = watched;
        self.navigationItem.prompt = failed ? @"Не удалось обновить отметку" : nil;
        [self refreshRows];
    }];
}
@end
