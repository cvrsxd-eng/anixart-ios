#import "EpisodeSelectViewController.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "PlayerViewController.h"
#import "LoadableView.h"
#include <algorithm>

@interface EpisodeSelectViewController () <LoadableViewDelegate, UISearchResultsUpdating> {
    BOOL _appeared;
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
    self.navigationItem.title = NSLocalizedString(@"app.episode_select.nav_item.title", @"");
    _search = [[UISearchController alloc] initWithSearchResultsController:nil];
    _search.obscuresBackgroundDuringPresentation = NO;
    _search.searchResultsUpdater = self;
    _search.searchBar.placeholder = @"Поиск по сериям";
    self.navigationItem.searchController = _search;
    self.definesPresentationContext = YES;
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    _table.backgroundColor = self.view.backgroundColor;
    _table.dataSource = self;
    _table.delegate = self;
    _table.rowHeight = 68;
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
    [_table reloadData];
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
        [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
        [self playIndex:i];
        return;
    }
    self.navigationItem.prompt = @"Сохранённая серия недоступна";
}
-(NSString*)nameAt:(size_t)index {
    NSString *name = TO_NSSTRING(_episodes[index]->name);
    return name.length ? name : [NSString stringWithFormat:@"Серия %lu",(unsigned long)index+1];
}
-(void)updateSearchResultsForSearchController:(UISearchController*)search {
    NSString *query = [search.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    _visible.clear();
    for (size_t i=0;i<_episodes.size();++i) {
        if (!query.length || [[self nameAt:i] localizedCaseInsensitiveContainsString:query]) _visible.push_back(i);
    }
    _empty.text = _episodes.empty() ? @"Серий пока нет" : @"Серия не найдена";
    _table.backgroundView = _visible.empty() && _loading.hidden ? _empty : nil;
    [_table reloadData];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return _visible.size(); }
-(NSString*)tableView:(UITableView*)table titleForHeaderInSection:(NSInteger)section {
    return [NSString stringWithFormat:@"%@   ·   %@   ·   %lu",_voice,_source,(unsigned long)_episodes.size()];
}
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"episode"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"episode"];
    size_t i = _visible[path.row];
    auto ep = _episodes[i];
    double time = [PlayerViewController progressForRelease:_releaseID source:_sourceID position:ep->position];
    cell.backgroundColor = [AppColorProvider foregroundColor1];
    cell.textLabel.text = [self nameAt:i];
    cell.textLabel.textColor = [AppColorProvider textColor];
    cell.detailTextLabel.textColor = [AppColorProvider textSecondaryColor];
    cell.imageView.image = [UIImage systemImageNamed:time > 0 ? @"play.circle.fill" : ep->is_watched ? @"checkmark.circle.fill" : @"play.circle"];
    cell.imageView.tintColor = [AppColorProvider primaryColor];
    NSString *detail = time > 0 ? [@"Продолжить с " stringByAppendingString:[PlayerViewController timeString:time]] :
        (ep->is_watched ? @"Просмотрено" : @"Смотреть");
    cell.detailTextLabel.text = ep->is_filler ? [detail stringByAppendingString:@"  ·  Филлер"] : detail;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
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
        [self->_pending addObject:key];
        done(YES);
        [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
            if (watched) api->episodes().add_watched_episode(self->_releaseID,self->_sourceID,ep->position);
            else api->episodes().remove_watched_episode(self->_releaseID,self->_sourceID,ep->position);
            return NO;
        } completion:^(BOOL failed) {
            [self->_pending removeObject:key];
            if (!failed) ep->is_watched = watched;
            self.navigationItem.prompt = failed ? @"Не удалось обновить отметку" : nil;
            [self->_table reloadData];
        }];
    }];
    action.image = [UIImage systemImageNamed:watched ? @"eye" : @"eye.slash"];
    return [UISwipeActionsConfiguration configurationWithActions:@[action]];
}
@end
