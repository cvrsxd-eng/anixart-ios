#import "PlaybackChoices.h"
#import "EpisodeSelectViewController.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "PlayerViewController.h"
#import "LoadableView.h"
#include <algorithm>

@interface EpisodeSelectViewController () <LoadableViewDelegate, UISearchResultsUpdating> {
    BOOL _reverse;
    UIButton *_sourceButton;
    NSArray<NSDictionary*> *_sources;
    NSNumber *_lastPreferred;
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
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0,0,320,128)];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16,6,288,34)];
    title.text = _voice;
    title.textColor = [AppColorProvider textColor];
    title.font = [UIFont systemFontOfSize:27 weight:UIFontWeightBold];
    _sourceButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _sourceButton.frame = CGRectMake(16,39,288,44);
    _sourceButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    _sourceButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    _sourceButton.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _sourceButton.showsMenuAsPrimaryAction = YES;
    [_sourceButton setTitleColor:[AppColorProvider primaryColor] forState:UIControlStateNormal];
    _filter = [[UISegmentedControl alloc] initWithItems:@[@"Все",@"Не смотрел",@"Смотрел",@"Филлеры"]];
    _filter.apportionsSegmentWidthsByContent = YES;
    _filter.selectedSegmentIndex = 0;
    _filter.frame = CGRectMake(16,84,288,32);
    _filter.backgroundColor = [AppColorProvider foregroundColor1];
    _filter.selectedSegmentTintColor = [AppColorProvider selectionSurface];
    [_filter setTitleTextAttributes:@{NSForegroundColorAttributeName:[AppColorProvider textColor],NSFontAttributeName:[UIFont systemFontOfSize:12 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [_filter addTarget:self action:@selector(refreshRows) forControlEvents:UIControlEventValueChanged];
    for (UIView *part in @[title,_sourceButton,_filter]) {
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
    [self loadSources];
}
-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    NSNumber *latest = [PlayerViewController preferredSourceFor:_releaseID voice:_typeID];
    if (latest && ![latest isEqual:_lastPreferred] && !_requesting) {
        _lastPreferred = latest;
        for (NSDictionary *entry in _sources) {
            if ([latest isEqual:entry[@"id"]] && static_cast<int64_t>(_sourceID) != latest.longLongValue) {
                [self selectSource:entry];
                return;
            }
        }
    }
    [self refreshRows];
}
-(void)didReloadForLoadableView:(LoadableView*)view {
    if (_sources.count) [self loadEpisodes]; else [self loadSources];
}
-(void)loadSources {
    _lastPreferred = [PlayerViewController preferredSourceFor:_releaseID voice:_typeID];
    _requesting = YES;
    _loading.hidden = NO;
    [_loading startLoading];
    NSMutableArray *rows = [NSMutableArray array];
    auto rid = _releaseID;
    auto tid = _typeID;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        for (auto item : api->episodes().get_release_sources(rid,tid))
            if (item) [rows addObject:AXSourceEntry(item)];
        return NO;
    } completion:^(BOOL failed) {
        self->_requesting = NO;
        if (failed || !rows.count) {
            [self->_loading endLoadingWithErrored:failed];
            self->_loading.hidden = !failed;
            if (!failed) {
                self->_empty.text = @"Нет доступных источников";
                self->_table.backgroundView = self->_empty;
            }
            return;
        }
        self->_sources = [rows copy];
        NSNumber *preferred = self->_source.length ? @(static_cast<int64_t>(self->_sourceID)) : self->_lastPreferred;
        NSDictionary *best = rows.firstObject;
        for (NSDictionary *entry in rows) {
            if ([preferred isEqual:entry[@"id"]]) { best = entry; break; }
            if ([entry[@"count"] integerValue] > [best[@"count"] integerValue]) best = entry;
        }
        [self selectSource:best];
    }];
}
-(void)selectSource:(NSDictionary*)selected {
    if (_requesting) return;
    _sourceID = anixart::EpisodeSourceID([selected[@"id"] longLongValue]);
    _source = selected[@"name"];
    NSString *label = _sources.count > 1 ? [NSString stringWithFormat:@"Источник · %@  ⌄",_source] : _source;
    [_sourceButton setTitle:label forState:UIControlStateNormal];
    _sourceButton.userInteractionEnabled = _sources.count > 1;
    NSMutableArray *actions = [NSMutableArray array];
    __weak EpisodeSelectViewController *owner = self;
    for (NSDictionary *entry in _sources) {
        NSString *name = [NSString stringWithFormat:@"%@ · %@",entry[@"name"],entry[@"detail"]];
        UIAction *a = [UIAction actionWithTitle:name image:nil identifier:nil handler:^(UIAction *action) {
            if (action.state != UIMenuElementStateOn) [owner selectSource:entry];
        }];
        if ([entry[@"id"] isEqual:selected[@"id"]]) a.state = UIMenuElementStateOn;
        [actions addObject:a];
    }
    _sourceButton.menu = [UIMenu menuWithTitle:@"Источник" children:actions];
    _episodes.clear();
    _visible.clear();
    _table.backgroundView = nil;
    [_table reloadData];
    [self loadEpisodes];
}
-(void)loadEpisodes {
    if (_requesting) return;
    _requesting = YES;
    _loading.hidden = NO;
    [_loading startLoading];
    _sourceButton.enabled = NO;
    __block std::vector<anixart::Episode::Ptr> results;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        results = api->episodes().get_release_episodes(self->_releaseID,self->_typeID,self->_sourceID,anixart::Episode::Sort::FromLeast);
        results.erase(std::remove(results.begin(), results.end(), nullptr), results.end());
        return NO;
    } completion:^(BOOL failed) {
        self->_requesting = NO;
        self->_sourceButton.enabled = YES;
        [self->_loading endLoadingWithErrored:failed];
        self->_loading.hidden = !failed;
        if (failed) return;
        self->_episodes = std::move(results);
        [self updateSearchResultsForSearchController:self->_search];
    }];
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
    _empty.text = !_sources.count ? @"Нет доступных источников" : _episodes.empty() ? @"Серий пока нет" : @"Серия не найдена";
    _table.backgroundView = _visible.empty() && _loading.hidden ? _empty : nil;
    [_table reloadData];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return _visible.size(); }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    AXChoiceCell *cell = [AXChoiceCell cellForTable:table];
    size_t i = _visible[path.row];
    auto ep = _episodes[i];
    double time = [PlayerViewController progressForRelease:_releaseID source:_sourceID position:ep->position];
    NSString *detail = [PlayerViewController episodeProgress:_releaseID source:_sourceID position:ep->position watched:ep->is_watched];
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
    auto sourceID = _sourceID;
    [self->_pending addObject:key];
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        if (watched) api->episodes().add_watched_episode(self->_releaseID,sourceID,ep->position);
        else api->episodes().remove_watched_episode(self->_releaseID,sourceID,ep->position);
        return NO;
    } completion:^(BOOL failed) {
        [self->_pending removeObject:key];
        if (!failed) ep->is_watched = watched;
        self.navigationItem.prompt = failed ? @"Не удалось обновить отметку" : nil;
        [self refreshRows];
    }];
}
@end
