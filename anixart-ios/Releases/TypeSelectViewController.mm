#import "TypeSelectViewController.h"
#import "EpisodeSelectViewController.h"
#import "PlaybackChoices.h"
#import "PlayerViewController.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "LoadableView.h"
#import "AppDataController.h"


static NSString *AXCount(int64_t count) {
    return count > 0 ? [NSString stringWithFormat:@"%lld эп.",(long long)count] : @"Нет серий";
}
NSDictionary *AXVoiceEntry(const anixart::EpisodeType::Ptr& type) {
    NSString *workers = TO_NSSTRING(type->workers) ?: @"";
    return @{@"id":@(static_cast<int64_t>(type->id)),@"name":TO_NSSTRING(type->name) ?: @"—",
             @"count":@(type->episodes_count),@"views":@(type->view_count),
             @"detail":workers.length ? [NSString stringWithFormat:@"%@ · %@",AXCount(type->episodes_count),workers] : AXCount(type->episodes_count),@"workers":workers};
}
NSDictionary *AXSourceEntry(const anixart::EpisodeSource::Ptr& source) {
    return @{@"id":@(static_cast<int64_t>(source->id)),@"name":TO_NSSTRING(source->name) ?: @"—",
             @"count":@(source->episodes_count),@"detail":AXCount(source->episodes_count)};
}
UIView *AXPlaybackTitle(NSString *title, NSString *context) {
    UILabel *main = [UILabel new];
    main.text = title;
    main.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
    main.textColor = [AppColorProvider textColor];
    UILabel *detail = [UILabel new];
    detail.font = [UIFont systemFontOfSize:13];
    detail.text = context;
    detail.hidden = !context.length;
    detail.textColor = [AppColorProvider textSecondaryColor];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[main,detail]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 1;
    stack.frame = CGRectMake(0,0,220,42);
    return stack;
}

@implementation AXChoiceCell {
    UILabel *_name, *_detail, *_initials, *_metric, *_badge;
    UIImageView *_eye, *_mark;
}
+(instancetype)cellForTable:(UITableView*)table {
    AXChoiceCell *cell = [table dequeueReusableCellWithIdentifier:@"ax-choice"];
    return cell ?: [[self alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ax-choice"];
}
-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString*)key {
    self = [super initWithStyle:style reuseIdentifier:key];
    if (!self) return nil;
    _name = [UILabel new];
    _detail = [UILabel new];
    _initials = [UILabel new];
    _metric = [UILabel new];
    _badge = [UILabel new];
    _eye = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"eye"]];
    _mark = [UIImageView new];
    _action = [UIButton buttonWithType:UIButtonTypeSystem];
    _action.showsMenuAsPrimaryAction = YES;
    _action.tintColor = [AppColorProvider textSecondaryColor];
    _action.accessibilityLabel = @"Действия";
    [_action setImage:[UIImage systemImageNamed:@"ellipsis"] forState:UIControlStateNormal];
    _action.imageView.transform = CGAffineTransformMakeRotation(M_PI_2);
    _name.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _detail.font = [UIFont systemFontOfSize:13];
    _metric.font = [UIFont systemFontOfSize:12];
    _metric.textAlignment = NSTextAlignmentRight;
    _metric.adjustsFontSizeToFitWidth = YES;
    _initials.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    _initials.adjustsFontSizeToFitWidth = YES;
    _initials.textAlignment = NSTextAlignmentCenter;
    _initials.layer.cornerRadius = 10;
    _initials.clipsToBounds = YES;
    _initials.backgroundColor = [AppColorProvider selectionSurface];
    _initials.textColor = [AppColorProvider primaryColor];
    _badge.font = [UIFont systemFontOfSize:9 weight:UIFontWeightBold];
    _badge.textAlignment = NSTextAlignmentCenter;
    _badge.textColor = [AppColorProvider primaryColor];
    _badge.layer.cornerRadius = 5;
    _badge.clipsToBounds = YES;
    _badge.backgroundColor = [AppColorProvider selectionSurface];
    _detail.textColor = _metric.textColor = _eye.tintColor = [AppColorProvider textSecondaryColor];
    _eye.contentMode = _mark.contentMode = UIViewContentModeScaleAspectFit;
    for (UIView *v in @[_initials,_name,_detail,_metric,_eye,_badge,_mark,_action]) [self.contentView addSubview:v];
    self.isAccessibilityElement = NO;
    return self;
}
-(void)configure:(NSDictionary*)entry active:(BOOL)active {
    BOOL voice = entry[@"views"] != nil, episode = entry[@"watched"] != nil;
    NSString *name = entry[@"name"];
    _name.text = name;
    _detail.text = entry[@"detail"];
    _name.textColor = active ? [AppColorProvider primaryColor] : [AppColorProvider textColor];
    self.backgroundColor = active ? [AppColorProvider foregroundColor1] : [AppColorProvider backgroundColor];
    _initials.hidden = _metric.hidden = _eye.hidden = !voice;
    if (voice) {
        NSRange range = [name rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,MIN((NSUInteger)2,name.length))];
        _initials.text = name.length ? [[name substringWithRange:range] uppercaseString] : @"♪";
        _metric.text = [AbbreviateNumberFormatter stringFromNumber:[entry[@"views"] longLongValue]];
    }
    _badge.hidden = ![entry[@"filler"] boolValue];
    _badge.text = @"ФИЛЛЕР";
    BOOL watched = [entry[@"watched"] boolValue];
    BOOL pinned = [entry[@"pinned"] boolValue];
    _mark.hidden = !(watched || active || pinned);
    _mark.image = [UIImage systemImageNamed:pinned ? @"pin.fill" : active ? @"play.fill" : @"checkmark.circle.fill"];
    _mark.tintColor = watched && !active ? UIColor.systemGreenColor : [AppColorProvider primaryColor];
    _action.menu = nil;
    _action.hidden = YES;
    self.separatorInset = UIEdgeInsetsMake(0,voice ? 80 : 16,0,16);
    _name.accessibilityLabel = active ? [@"Выбрано · " stringByAppendingString:name] : name;
    _detail.font = [UIFont systemFontOfSize:episode ? 12 : 13];
    _detail.adjustsFontSizeToFitWidth = episode;
    _detail.minimumScaleFactor = .75;
    [self setNeedsLayout];
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width, mid = self.contentView.bounds.size.height/2;
    CGFloat x = _initials.hidden ? 16 : 80, right = width-16;
    _initials.frame = CGRectMake(16,mid-24,48,48);
    if (!_action.hidden) { _action.frame = CGRectMake(width-48,mid-24,44,48); right = width-48; }
    if (!_eye.hidden) {
        _eye.frame = CGRectMake(right-16,mid-8,16,16);
        CGFloat metric = MIN(56,ceil(_metric.intrinsicContentSize.width));
        _metric.frame = CGRectMake(right-20-metric,mid-10,metric,20);
        right -= metric+30;
    }
    if (!_mark.hidden) { _mark.frame = CGRectMake(right-22,mid-10,20,20); right -= 32; }
    if (!_badge.hidden) { _badge.frame = CGRectMake(right-54,mid-9,54,18); right -= 62; }
    _name.frame = CGRectMake(x,mid-20,MAX(1,right-x),20);
    _detail.frame = CGRectMake(x,mid+2,MAX(1,right-x),17);
}
@end

@interface AXChoiceList () <UISearchResultsUpdating,LoadableViewDelegate>
@end
@implementation AXChoiceList {
    NSArray<NSDictionary*> *_rows;
    NSInteger _order;
    LoadableView *_loader;
}
-(void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.titleView = AXPlaybackTitle(self.voices ? @"Озвучка" : @"Источник",self.context);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.backgroundColor = [AppColorProvider backgroundColor];
    self.tableView.rowHeight = self.voices ? 72 : 56;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    if (self.inPlayer)
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeChoices)];
    if (self.voices) {
        UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
        search.searchBar.placeholder = @"Студия или участник";
        search.obscuresBackgroundDuringPresentation = NO;
        search.searchResultsUpdater = self;
        self.navigationItem.searchController = search;
        self.definesPresentationContext = YES;
    }
    if (self.heading.length) {
        UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0,0,320,58)];
        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16,6,288,46)];
        title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        title.text = self.heading;
        title.font = [UIFont systemFontOfSize:27 weight:UIFontWeightBold];
        title.textColor = [AppColorProvider textColor];
        [header addSubview:title];
        self.tableView.tableHeaderView = header;
    }
    [self rebuild];
    if (!self.items) [self loadRows];
}
-(void)closeChoices { [self.navigationController.presentingViewController dismissViewControllerAnimated:YES completion:nil]; }
-(void)didReloadForLoadableView:(LoadableView*)view { [self loadRows]; }
-(NSArray*)entriesFromAPI:(anixart::Api*)api { return @[]; }
-(void)loadRows {
    if (!_loader) {
        _loader = [LoadableView new];
        _loader.delegate = self;
    }
    self.tableView.backgroundView = _loader;
    [_loader startLoading];
    __block NSArray *rows;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        rows = [self entriesFromAPI:api];
        return NO;
    } completion:^(BOOL failed) {
        [self->_loader endLoadingWithErrored:failed];
        if (!failed) {
            self.items = rows;
            [self rebuild];
        }
    }];
}
-(void)updateSearchResultsForSearchController:(UISearchController*)search { [self rebuild]; }
-(NSString*)pinKey {
    auto uid = [[AppDataController sharedInstance] getMyProfileID];
    return [NSString stringWithFormat:@"player.pinnedVoice.%lld",(long long)static_cast<int64_t>(uid)];
}
-(UISwipeActionsConfiguration*)tableView:(UITableView*)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath*)path {
    if (!self.voices || path.row >= _rows.count) return nil;
    NSDictionary *entry = _rows[path.row];
    BOOL pinned = [entry[@"pinned"] boolValue];
    UIContextualAction *pin = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
        title:pinned ? @"Открепить" : @"Закрепить" handler:^(UIContextualAction *action,UIView *view,void (^done)(BOOL)) {
        if (pinned) [NSUserDefaults.standardUserDefaults removeObjectForKey:self.pinKey];
        else [NSUserDefaults.standardUserDefaults setObject:entry[@"id"] forKey:self.pinKey];
        done(YES);
        [self rebuild];
    }];
    pin.image = [UIImage systemImageNamed:pinned ? @"pin.slash" : @"pin"];
    return [UISwipeActionsConfiguration configurationWithActions:@[pin]];
}
-(void)rebuild {
    NSArray *options = self.voices ? @[@"По умолчанию",@"По названию",@"По числу серий",@"По просмотрам"] : @[@"По умолчанию",@"По названию",@"По числу серий"];
    NSMutableArray *actions = [NSMutableArray array];
    __weak AXChoiceList *owner = self;
    for (NSInteger i=0;i<options.count;i++) {
        UIAction *a = [UIAction actionWithTitle:options[i] image:nil identifier:nil handler:^(UIAction *action) {
            AXChoiceList *list = owner;
            if (!list) return;
            list->_order = i;
            [list rebuild];
        }];
        a.state = _order == i ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:a];
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.arrow.down"] menu:[UIMenu menuWithTitle:@"Сортировка" children:actions]];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = @"Сортировка";
    if (!self.items) return;
    NSString *q = [self.navigationItem.searchController.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSMutableArray *rows = [NSMutableArray array];
    for (NSDictionary *entry in self.items)
        if (!q.length || [entry[@"name"] localizedCaseInsensitiveContainsString:q] || [entry[@"workers"] localizedCaseInsensitiveContainsString:q]) [rows addObject:entry];
    if (_order) {
        NSString *key = _order == 3 ? @"views" : @"count";
        [rows sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return self->_order == 1 ? [a[@"name"] localizedStandardCompare:b[@"name"]] : [(NSNumber*)b[key] compare:a[key]];
        }];
    }
    if (self.voices) {
        NSNumber *pin = [NSUserDefaults.standardUserDefaults objectForKey:self.pinKey];
        NSUInteger i = [rows indexOfObjectPassingTest:^BOOL(NSDictionary *entry,NSUInteger index,BOOL *stop) {
            return [pin isEqual:entry[@"id"]];
        }];
        if (i != NSNotFound) {
            NSMutableDictionary *first = [rows[i] mutableCopy];
            first[@"pinned"] = @YES;
            [rows removeObjectAtIndex:i];
            [rows insertObject:first atIndex:0];
        }
    }
    _rows = rows;
    UILabel *empty = [UILabel new];
    empty.textAlignment = NSTextAlignmentCenter;
    empty.textColor = [AppColorProvider textSecondaryColor];
    empty.text = q.length ? @"Ничего не найдено" : self.voices ? @"Озвучек пока нет" : @"Нет доступных источников";
    self.tableView.backgroundView = rows.count ? nil : empty;
    [self.tableView reloadData];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return _rows.count; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    AXChoiceCell *cell = [AXChoiceCell cellForTable:table];
    NSDictionary *entry = _rows[path.row];
    [cell configure:entry active:[self.selectedID isEqual:entry[@"id"]]];
    return cell;
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)path {
    [table deselectRowAtIndexPath:path animated:YES];
    NSDictionary *entry = _rows[path.row];
    void (^choose)(void) = ^{ if (self.pick) self.pick(entry); };
    if (self.navigationItem.searchController.active)
        [self.navigationItem.searchController dismissViewControllerAnimated:YES completion:choose];
    else choose();
}
@end

@implementation TypeSelectViewController {
    anixart::ReleaseID _rid;

}
-(instancetype)initWithReleaseID:(anixart::ReleaseID)rid {
    self = [super initWithStyle:UITableViewStylePlain];
    if (!self) return nil;
    _rid = rid;
    self.voices = YES;
    return self;
}
-(void)viewDidLoad {
    self.context = self.releaseTitle;
    __weak TypeSelectViewController *owner = self;
    self.pick = ^(NSDictionary *entry) {
        TypeSelectViewController *vc = owner;
        if (!vc) return;
        EpisodeSelectViewController *next = [[EpisodeSelectViewController alloc] initWithReleaseID:vc->_rid typeID:anixart::EpisodeTypeID([entry[@"id"] longLongValue]) typeName:entry[@"name"] sourceID:anixart::EpisodeSourceID(0) sourceName:@""];
        next.releaseTitle = vc.releaseTitle;
        [vc.navigationController pushViewController:next animated:YES];
    };
    [super viewDidLoad];
}
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    NSDictionary *session = [PlayerViewController lastSession:_rid];
    self.selectedID = session[@"type"];
    [self rebuild];
}
-(NSArray*)entriesFromAPI:(anixart::Api*)api {
    NSMutableArray *rows = [NSMutableArray array];
    for (auto item : api->episodes().get_release_types(_rid))
        if (item) [rows addObject:AXVoiceEntry(item)];
    return rows;
}
@end
