//
//  DiscoverViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 28.08.2024.
//"

#import <Foundation/Foundation.h>
#import "DiscoverViewController.h"
#import "ReleaseViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppColor.h"
#import "LoadableView.h"
#import "FilterViewController.h"
#import "CollectionsCollectionViewController.h"
#import "ReleasesCollectionViewController.h"
#import "CommentsTableViewController.h"
#import "DynamicTableView.h"
#import "CommentRepliesViewController.h"
#import "ReleasesTableViewController.h"
#import "SegmentedPageViewController.h"
#import "NamedSectionView.h"
#import "ReleasesPopularPageViewController.h"

@interface WeeklyScheduleController : UITableViewController
@property(nonatomic, strong) NSArray<NSString*> *keys;
@property(nonatomic, strong) NSDictionary *schedule;
@property(nonatomic, strong) UISegmentedControl *days;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@end

@implementation WeeklyScheduleController
-(void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"app.discover.schedule", @"");
    _keys = @[@"monday",@"tuesday",@"wednesday",@"thursday",@"friday",@"saturday",@"sunday"];
    _days = [[UISegmentedControl alloc] initWithItems:@[@"Пн",@"Вт",@"Ср",@"Чт",@"Пт",@"Сб",@"Вс"]];
    _days.selectedSegmentIndex = ([NSCalendar.currentCalendar component:NSCalendarUnitWeekday fromDate:NSDate.date] + 5) % 7;
    _days.selectedSegmentTintColor = [AppColorProvider selectionSurface];
    [_days addTarget:self action:@selector(showDay) forControlEvents:UIControlEventValueChanged];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,60)];
    _days.frame = CGRectInset(header.bounds,12,10);
    _days.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [header addSubview:_days];
    self.tableView.tableHeaderView = header;
    self.tableView.rowHeight = 78;
    self.tableView.backgroundColor = [AppColorProvider backgroundColor];
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(fetchSchedule) forControlEvents:UIControlEventValueChanged];
    [self fetchSchedule];
}
-(NSArray*)entries {
    if (!_days || _days.selectedSegmentIndex < 0 || _days.selectedSegmentIndex >= _keys.count) return @[];
    id items = _schedule[_keys[_days.selectedSegmentIndex]];
    if (![items isKindOfClass:NSArray.class]) return @[];
    return [items filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id item, NSDictionary *bindings) {
        return [item isKindOfClass:NSDictionary.class] && [item[@"id"] isKindOfClass:NSNumber.class];
    }]];
}
-(void)showDay {
    UILabel *label = [UILabel new];
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = [AppColorProvider textSecondaryColor];
    label.text = _schedule ? @"На этот день серий нет" : @"Не удалось загрузить. Потяни вниз для повтора";
    label.numberOfLines = 0;
    self.tableView.backgroundView = self.entries.count ? nil : label;
    [self.tableView reloadData];
}
-(void)fetchSchedule {
    if (_task) return;
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    [spinner startAnimating];
    self.tableView.backgroundView = spinner;
    __weak WeeklyScheduleController *weakSelf = self;
    NSURL *url = [NSURL URLWithString:@"https://api-s.anixsekai.com/schedule"];
    _task = [NSURLSession.sharedSession dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        id json = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            WeeklyScheduleController *owner = weakSelf;
            if (!owner) return;
            owner.task = nil;
            [owner.refreshControl endRefreshing];
            if ([json isKindOfClass:NSDictionary.class] && [json[@"monday"] isKindOfClass:NSArray.class])
                owner.schedule = json;
            [owner showDay];
        });
    }];
    [_task resume];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return self.entries.count; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)index {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"day"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"day"];
    NSDictionary *entry = self.entries[index.row];
    cell.backgroundColor = [AppColorProvider backgroundColor];
    cell.textLabel.numberOfLines = 2;
    cell.textLabel.text = [entry[@"title_ru"] isKindOfClass:NSString.class] ? entry[@"title_ru"] : @"—";
    id released = entry[@"episodes_released"];
    cell.detailTextLabel.text = [released isKindOfClass:NSNumber.class] ? [NSString stringWithFormat:@"Вышло серий  %@", released] : nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)index {
    [table deselectRowAtIndexPath:index animated:YES];
    NSNumber *number = self.entries[index.row][@"id"];
    if (![number isKindOfClass:NSNumber.class]) return;
    auto rid = static_cast<anixart::ReleaseID>([number longLongValue]);
    [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:rid] animated:YES];
}
-(void)dealloc { [_task cancel]; }
@end

@class DiscoverInterestingView;
@class DiscoverOptionsView;

@protocol DiscoverInterestingViewDelegate <NSObject>
-(void)discoverInterestingView:(DiscoverInterestingView*)interesting_view didSelectInteresting:(anixart::Interesting::Ptr)interesting;
@end

@protocol DiscoverOptionsViewDelegate
-(void)didFilterPressedForDiscoverOptionsView:(DiscoverOptionsView*)view;
-(void)didPopularPressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
-(void)didSchedulePressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
-(void)didCollectionsPressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
-(void)didRandomPressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
@end

@interface DiscoverInterestingViewCell : UICollectionViewCell
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UILabel* description_label;
@property(nonatomic, retain) LoadableImageView* image_view;
@property(nonatomic, strong) UIProgressView *progress;

+(NSString*)getIdentifier;
-(instancetype)initWithFrame:(CGRect)frame;

-(void)setImageUrl:(NSURL*)image_url;
-(void)setTitle:(NSString*)title;
-(void)setDescription:(NSString*)description;
@end

@interface DiscoverInterestingView : UIView <UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, LoadableViewDelegate> {
    BOOL _refreshing;
    std::vector<anixart::Interesting::Ptr> _interesting_arr;
    CGFloat _previousWidth;
    NSTimer *_carouselTimer;
    double _elapsed;
    NSInteger _currentBanner;
}
@property(nonatomic, weak) id<DiscoverInterestingViewDelegate> delegate;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) LoadableView* loadable_view;
@property(nonatomic, retain) UICollectionView* collection_view;

-(instancetype)init;

-(void)refresh;

@end

@interface DiscoverOptionsCollectionViewCell : UICollectionViewCell
@property(nonatomic, retain) UILabel* name_label;
@property(nonatomic, retain) UIImageView* image_view;

+(NSString*)getIdentifier;

-(void)setName:(NSString*)name;
-(void)setImage:(UIImage *)image;
@end

@interface DiscoverOptionsView : UIView <UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout>
@property(nonatomic, weak) id<DiscoverOptionsViewDelegate> delegate;
@property(nonatomic, retain) UICollectionView* options_collection_view;
@property(nonatomic, retain) NSLayoutConstraint* height_constraint;

-(instancetype)init;
@end

@interface DiscoverViewController () <DiscoverInterestingViewDelegate, DiscoverOptionsViewDelegate, CommentsTableViewControllerDelegate>
@property(nonatomic) LibanixartApi* api_proxy;
@property(nonatomic, retain) UIScrollView* scroll_view;
@property(nonatomic, retain) UIStackView* content_stack_view;

@property(nonatomic, retain) DiscoverInterestingView* interesting_view;
@property(nonatomic, retain) DiscoverOptionsView* options_view;
@property(nonatomic, retain) ReleasesCollectionViewController* recomended_view_controller;
@property(nonatomic, retain) NamedSectionView* recomended_section_view;
@property(nonatomic, retain) ReleasesCollectionViewController* discussing_view_controller;
@property(nonatomic, retain) NamedSectionView* discussing_section_view;
@property(nonatomic, retain) ReleasesCollectionViewController* watching_view_controller;
@property(nonatomic, retain) NamedSectionView* watching_section_view;
@property(nonatomic, retain) CollectionsCollectionViewController* collections_view_controller;
@property(nonatomic, retain) NamedSectionView* collections_section_view;
@property(nonatomic, retain) CommentsTableViewController* comments_view_controller;
@property(nonatomic, retain) NamedSectionView* comments_section_view;

@end

@implementation DiscoverInterestingViewCell

+(NSString*)getIdentifier {
    return @"DiscoverInterestingViewCell";
}

-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];

    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    _image_view = [LoadableImageView new];
    _image_view.layer.cornerRadius = 16;
    _image_view.layer.cornerCurve = kCACornerCurveContinuous;
    _image_view.clipsToBounds = YES;
    _image_view.contentMode = UIViewContentModeScaleAspectFill;
    _title_label = [UILabel new];
    _title_label.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    _description_label = [UILabel new];
    _description_label.numberOfLines = 2;
    _description_label.font = [UIFont systemFontOfSize:14.5];
    _progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _progress.trackTintColor = [UIColor colorWithWhite:0 alpha:.15];
    _progress.progressTintColor = UIColor.whiteColor;
    [self.contentView addSubview:_image_view];
    [_image_view addSubview:_progress];
    [self.contentView addSubview:_title_label];
    [self.contentView addSubview:_description_label];
}
-(void)setupLayout {
    self.backgroundColor = [AppColorProvider backgroundColor];
    _image_view.backgroundColor = [AppColorProvider foregroundColor1];
    _title_label.textColor = [AppColorProvider textColor];
    _description_label.textColor = [AppColorProvider textSecondaryColor];
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.contentView.bounds);
    CGFloat picture = floor(width * 9.0 / 16);
    _image_view.frame = CGRectMake(0,0,width,picture);
    _progress.frame = CGRectMake(0,picture-3,width,3);
    _title_label.frame = CGRectMake(4,picture+8,MAX(1,width-8),22);
    _description_label.frame = CGRectMake(4,picture+32,MAX(1,width-8),36);
    [_description_label sizeToFit];
}

-(void)traitCollectionDidChange:(UITraitCollection *)previous_trait_collection {
    [super traitCollectionDidChange:previous_trait_collection];
    [self setupLayout];
}

-(void)setImageUrl:(NSURL*)image_url {
    [_image_view tryLoadImageWithURL:image_url];
}
-(void)setTitle:(NSString*)title {
    _title_label.text = title;
    [_title_label sizeToFit];
}
-(void)setDescription:(NSString*)description {
    _description_label.text = description;
    [_description_label sizeToFit];
}

@end

@implementation DiscoverInterestingView

-(CGFloat)bannerWidth {
    return MIN(400,MAX(1,self.bounds.size.width-52));
}
-(CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric,ceil([self bannerWidth]*9.0/16)+74);
}
-(void)layoutSubviews {
    [super layoutSubviews];
    if (_previousWidth == self.bounds.size.width) return;
    _previousWidth = self.bounds.size.width;
    [self invalidateIntrinsicContentSize];
    [_collection_view.collectionViewLayout invalidateLayout];
    [_collection_view setContentOffset:CGPointZero animated:NO];
    _currentBanner = 0;
    _elapsed = 0;
}
-(void)didMoveToWindow {
    [super didMoveToWindow];
    [_carouselTimer invalidate];
    _carouselTimer = nil;
    if (!self.window) return;
    __weak DiscoverInterestingView *weakSelf = self;
    _carouselTimer = [NSTimer scheduledTimerWithTimeInterval:.1 repeats:YES block:^(NSTimer *timer) {
        DiscoverInterestingView *owner = weakSelf;
        if (!owner) { [timer invalidate]; return; }
        [owner advanceCarousel];
    }];
}
-(void)advanceCarousel {
    BOOL enabled = _interesting_arr.size() > 1 && !UIAccessibilityIsReduceMotionEnabled() && !UIAccessibilityIsVoiceOverRunning();
    if (!_collection_view.window || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    if (CGRectGetMaxY([self convertRect:self.bounds toView:self.window]) <= 0) return;
    if (_collection_view.dragging || _collection_view.decelerating || _collection_view.tracking) return;
    if (enabled) _elapsed += .1;
    for (DiscoverInterestingViewCell *cell in _collection_view.visibleCells) {
        NSInteger index = [_collection_view indexPathForCell:cell].item;
        cell.progress.hidden = !enabled || index != _currentBanner;
        cell.progress.progress = MIN(1,_elapsed/7);
    }
    if (!enabled || _elapsed < 7) return;
    _elapsed = 0;
    _currentBanner = (_currentBanner+1) % _interesting_arr.size();
    [self scrollToBanner:_currentBanner animated:_currentBanner != 0];
}
-(CGFloat)offsetForBanner:(NSInteger)index {
    CGFloat maximum = MAX(0,_collection_view.contentSize.width-_collection_view.bounds.size.width);
    return MIN(maximum,MAX(0,index*([self bannerWidth]+12)));
}
-(void)scrollToBanner:(NSInteger)index animated:(BOOL)animated {
    [_collection_view setContentOffset:CGPointMake([self offsetForBanner:index],0) animated:animated];
}
-(void)scrollViewWillBeginDragging:(UIScrollView*)scrollView { _elapsed = 0; }
-(void)scrollViewWillEndDragging:(UIScrollView*)scrollView withVelocity:(CGPoint)velocity targetContentOffset:(inout CGPoint*)target {
    if (_interesting_arr.empty()) return;
    CGFloat stride = [self bannerWidth]+12;
    NSInteger index = (NSInteger)round(target->x/stride);
    if (fabs(velocity.x) > .25) index = _currentBanner + (velocity.x > 0 ? 1 : -1);
    _currentBanner = MAX(0,MIN(index,(NSInteger)_interesting_arr.size()-1));
    target->x = [self offsetForBanner:_currentBanner];
    _elapsed = 0;
}

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    
    [self setup];
    [self setupLayout];
    
    return self;
}
-(void)setup {
    _loadable_view = [LoadableView new];
    _loadable_view.delegate = self;
    
    UICollectionViewFlowLayout* layout = [UICollectionViewFlowLayout new];
    self.layoutMargins = UIEdgeInsetsZero;
    self.insetsLayoutMarginsFromSafeArea = NO;
    layout.minimumLineSpacing = 12;
    layout.sectionInset = UIEdgeInsetsMake(0,16,0,16);
    layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    _collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    [_collection_view registerClass:DiscoverInterestingViewCell.class forCellWithReuseIdentifier:[DiscoverInterestingViewCell getIdentifier]];
    _collection_view.dataSource = self;
    _collection_view.delegate = self;
    _collection_view.showsHorizontalScrollIndicator = NO;

    _collection_view.decelerationRate = UIScrollViewDecelerationRateFast;
    [self addSubview:_collection_view];
    [self addSubview:_loadable_view];
    
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    _collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_collection_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_collection_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_collection_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_collection_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor],
        
        [_loadable_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_loadable_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_loadable_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_loadable_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}

-(void)setupLayout {
    self.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)didReloadForLoadableView:(LoadableView*)view { [self refresh]; }
-(void)refresh {
    if (_refreshing) return;
    _refreshing = YES;
    if (_interesting_arr.empty()) {
        _loadable_view.hidden = NO;
        [_loadable_view startLoading];
    }
    __block std::vector<anixart::Interesting::Ptr> new_items;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        auto pages = api->search().interesting();
        if (!pages) return YES;
        for (auto item : pages->get()) if (item) new_items.push_back(item);
        return new_items.empty();
    } completion:^(BOOL failed) {
        self->_refreshing = NO;
        BOOL error = failed && self->_interesting_arr.empty();
        [self->_loadable_view endLoadingWithErrored:error];
        self->_loadable_view.hidden = !error;
        if (failed) return;
        self->_interesting_arr = std::move(new_items);
        self->_elapsed = 0;
        self->_currentBanner = 0;
        self->_collection_view.contentOffset = CGPointZero;
        [self->_collection_view reloadData];
    }];
}

-(NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return _interesting_arr.size();
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    DiscoverInterestingViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[DiscoverInterestingViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = [index_path item];
    anixart::Interesting::Ptr& interesting = _interesting_arr[index];
    NSURL* image_url = [NSURL URLWithString:TO_NSSTRING(interesting->image_url)];
    
    cell.progress.hidden = YES;
    [cell setImageUrl:image_url];
    [cell setTitle:TO_NSSTRING(interesting->title)];
    [cell setDescription:TO_NSSTRING(interesting->description)];
    return cell;
}

-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    return CGSizeMake([self bannerWidth],MAX(1,collection_view.bounds.size.height));
}

-(void)collectionView:(UICollectionView *)collection_view didSelectItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    anixart::Interesting::Ptr& interesting = _interesting_arr[index];
    
    [_delegate discoverInterestingView:self didSelectInteresting:interesting];
}

@end

@implementation DiscoverOptionsCollectionViewCell

+(NSString*)getIdentifier {
    return @"DiscoverOptionsCollectionViewCell";
}

-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    _image_view = [UIImageView new];
    _image_view.contentMode = UIViewContentModeCenter;
    _image_view.layer.cornerRadius = 15;
    _image_view.clipsToBounds = YES;
    _name_label = [UILabel new];
    _name_label.textAlignment = NSTextAlignmentCenter;
    _name_label.adjustsFontSizeToFitWidth = YES;
    _name_label.minimumScaleFactor = .72;
    _name_label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    [self.contentView addSubview:_image_view];
    [self.contentView addSubview:_name_label];
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    _image_view.frame = CGRectMake((width-48)/2, 1, 48, 48);
    _name_label.frame = CGRectMake(0,55,width,18);
}
-(void)setupLayout {
    _image_view.backgroundColor = [AppColorProvider foregroundColor1];
    _image_view.tintColor = [AppColorProvider primaryColor];
    _name_label.textColor = [AppColorProvider textColor];
}
-(void)setName:(NSString *)name {
    _name_label.text = name;
    [_name_label sizeToFit];
}

-(void)setImage:(UIImage*)image {
    _image_view.image = image;
}

@end

@implementation DiscoverOptionsView

-(instancetype)init {
    self = [super init];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    UICollectionViewFlowLayout* layout = [UICollectionViewFlowLayout new];
    layout.scrollDirection = UICollectionViewScrollDirectionVertical;
    layout.sectionInset = UIEdgeInsetsZero;
    layout.minimumInteritemSpacing = 0;
    layout.minimumLineSpacing = 0;
    _options_collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];;
    [_options_collection_view registerClass:DiscoverOptionsCollectionViewCell.class forCellWithReuseIdentifier:[DiscoverOptionsCollectionViewCell getIdentifier]];;
    _options_collection_view.dataSource = self;
    _options_collection_view.delegate = self;
    
    [self addSubview:_options_collection_view];
    
    _options_collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    _height_constraint = [_options_collection_view.heightAnchor constraintEqualToConstant:76];
    [NSLayoutConstraint activateConstraints:@[
        [_options_collection_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_options_collection_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_options_collection_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        _height_constraint,
        [_options_collection_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}
-(void)setupLayout {
    self.backgroundColor = [UIColor clearColor];
    _options_collection_view.backgroundColor = [UIColor clearColor];
}

-(void)layoutSubviews {
    [super layoutSubviews];
    _options_collection_view.scrollEnabled = NO;
}

-(NSInteger)collectionView:(UICollectionView *)collection_view numberOfItemsInSection:(NSInteger)section {
    return 5;
}

-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    return CGSizeMake(MAX(1,floor(collection_view.bounds.size.width / 5)), 76);
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    DiscoverOptionsCollectionViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[DiscoverOptionsCollectionViewCell getIdentifier] forIndexPath:index_path];
    
    switch (index) {
        case 0:
            [cell setName:NSLocalizedString(@"app.discover.popular", "")];
            [cell setImage:[UIImage systemImageNamed:@"flame"]];
            break;
        case 1:
            [cell setName:NSLocalizedString(@"app.discover.schedule", "")];
            [cell setImage:[UIImage systemImageNamed:@"calendar"]];
            break;
        case 2:
            [cell setName:NSLocalizedString(@"app.discover.collections", "")];
            [cell setImage:[UIImage systemImageNamed:@"rectangle.stack"]];
            break;
        case 3:
            [cell setName:@"Фильтр"];
            [cell setImage:[UIImage systemImageNamed:@"slider.horizontal.3"]];
            break;
        case 4:
            [cell setName:NSLocalizedString(@"app.discover.random", "")];
            [cell setImage:[UIImage systemImageNamed:@"shuffle"]];
            break;
        default:
            [cell setName:nil];
            [cell setImage:nil];
    }

    return cell;
}

-(void)collectionView:(UICollectionView *)collection_view didSelectItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    
    switch (index) {
        case 0:
            [self onPopularCellSelected];
            break;
        case 1:
            [self onScheduleCellSelected];
            break;
        case 2:
            [self onCollectionsCellSelected];
            break;
        case 3:
            [_delegate didFilterPressedForDiscoverOptionsView:self];
            break;
        case 4:
            [self onRandomCellSelected];
            break;
    }
}

-(void)onPopularCellSelected {
    [_delegate didPopularPressedForDiscoverOptionsView:self];
}
-(void)onScheduleCellSelected {
    [_delegate didSchedulePressedForDiscoverOptionsView:self];
}
-(void)onCollectionsCellSelected {
    [_delegate didCollectionsPressedForDiscoverOptionsView:self];
}
-(void)onRandomCellSelected {
    [_delegate didRandomPressedForDiscoverOptionsView:self];
}

@end

@implementation DiscoverViewController

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];

    [self setup];
    [self setupLayout];
    [self refresh];
}

-(void)setup {
    _scroll_view = [UIScrollView new];
    
    _content_stack_view = [UIStackView new];
    _content_stack_view.axis = UILayoutConstraintAxisVertical;
    _content_stack_view.distribution = UIStackViewDistributionEqualSpacing;
    _content_stack_view.alignment = UIStackViewAlignmentCenter;
    _content_stack_view.spacing = 18;
    
    _interesting_view = [DiscoverInterestingView new];
    _interesting_view.delegate = self;
    
    _options_view = [DiscoverOptionsView new];
    _options_view.delegate = self;
    
    _recomended_view_controller = [[ReleasesCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _recomended_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_recomended_view_controller];
    
    _recomended_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.recomended", "") view:_recomended_view_controller.view];
    _recomended_section_view.layoutMargins = UIEdgeInsetsMake(10, 0, 0, 0);
    
    _discussing_view_controller = [[ReleasesCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _discussing_view_controller.discussionRows = YES;
    _discussing_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_discussing_view_controller];
    
    _discussing_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.discussing", "") view:_discussing_view_controller.view];
    _discussing_section_view.layoutMargins = UIEdgeInsetsMake(10, 0, 0, 0);
    
    _watching_view_controller = [[ReleasesCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _watching_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_watching_view_controller];
    
    _watching_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.watching", "") view:_watching_view_controller.view];
    _watching_section_view.layoutMargins = UIEdgeInsetsMake(10, 0, 0, 0);
    
    _collections_view_controller = [[CollectionsCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _collections_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_collections_view_controller];
    
    _collections_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.week_collections", "") view:_collections_view_controller.view];
    _collections_section_view.layoutMargins = UIEdgeInsetsMake(10, 0, 0, 0);
    
    _comments_view_controller = [[CommentsTableViewController alloc] initWithTableView:[DynamicTableView new] pages:_api_proxy.api->search().comments_week()];
    _comments_view_controller.enable_origin_reference = YES;
    _comments_view_controller.is_container_view_controller = YES;
    _comments_view_controller.delegate = self;
    [self addChildViewController:_comments_view_controller];
    
    _comments_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.week_comments", "") view:_comments_view_controller.view];
    _comments_section_view.layoutMargins = UIEdgeInsetsMake(10, 0, 0, 0);

    [self.view addSubview:_scroll_view];
    [_scroll_view addSubview:_content_stack_view];
    [_content_stack_view addArrangedSubview:_interesting_view];
    [_content_stack_view addArrangedSubview:_options_view];
    [_content_stack_view addArrangedSubview:_watching_section_view];
    [_content_stack_view addArrangedSubview:_discussing_section_view];
    [_content_stack_view addArrangedSubview:_recomended_section_view];
    [_content_stack_view addArrangedSubview:_collections_section_view];
    [_content_stack_view addArrangedSubview:_comments_section_view];
    for (UIViewController *child in self.childViewControllers) [child didMoveToParentViewController:self];
    
    _scroll_view.translatesAutoresizingMaskIntoConstraints = NO;
    _content_stack_view.translatesAutoresizingMaskIntoConstraints = NO;
    _interesting_view.translatesAutoresizingMaskIntoConstraints = NO;
    _options_view.translatesAutoresizingMaskIntoConstraints = NO;
    _recomended_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _discussing_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _watching_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _collections_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _comments_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_scroll_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scroll_view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll_view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scroll_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        
        [_content_stack_view.topAnchor constraintEqualToAnchor:_scroll_view.topAnchor],
        [_content_stack_view.leadingAnchor constraintEqualToAnchor:_scroll_view.leadingAnchor],
        [_content_stack_view.trailingAnchor constraintEqualToAnchor:_scroll_view.trailingAnchor],
        [_content_stack_view.widthAnchor constraintEqualToAnchor:_scroll_view.widthAnchor],
        [_content_stack_view.bottomAnchor constraintEqualToAnchor:_scroll_view.bottomAnchor],
        
        [_interesting_view.widthAnchor constraintEqualToAnchor:_content_stack_view.widthAnchor],
        [_options_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_recomended_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.widthAnchor],
        [_recomended_section_view.heightAnchor constraintEqualToConstant:290],
        [_discussing_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.widthAnchor],
        [_discussing_section_view.heightAnchor constraintEqualToConstant:386],
        [_watching_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.widthAnchor],
        [_watching_section_view.heightAnchor constraintEqualToConstant:290],
        [_collections_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.widthAnchor],
        [_collections_section_view.heightAnchor constraintEqualToConstant:250],
        [_comments_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.widthAnchor],
        [_comments_section_view.heightAnchor constraintGreaterThanOrEqualToConstant:200],
    ]];
}

-(void)refresh {
    [_interesting_view refresh];
    
    ReleasesPageableDataProvider* recomended_data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:_api_proxy.api->search().recomendations(0)];
    [_recomended_view_controller setReleasesPageableDataProvider:recomended_data_provider];
    
    ReleasesPageableDataProvider* discussing_data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:_api_proxy.api->search().discussing()];
    [_discussing_view_controller setReleasesPageableDataProvider:discussing_data_provider];
    
    ReleasesPageableDataProvider* watching_data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:_api_proxy.api->search().currently_watching(0)];
    [_watching_view_controller setReleasesPageableDataProvider:watching_data_provider];
    
    CollectionsPageableDataProvider* week_collections_data_provider = [[CollectionsPageableDataProvider alloc] initWithPages:_api_proxy.api->collections().all_collections(anixart::Collection::Sort::WeekPopular, 2, 0)];
    [_collections_view_controller setDataProvider:week_collections_data_provider];
    
    CommentsPageableDataProvider* comments_data_provider = [[CommentsPageableDataProvider alloc] initWithPages:_api_proxy.api->search().comments_week()];
    [_comments_view_controller setDataProvider:comments_data_provider];
}

-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}

-(IBAction)onFilterBarButtonPressed:(UIBarButtonItem*)sender {
    [self.navigationController pushViewController:[FilterViewController new] animated:YES];
}

-(void)didPopularPressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[ReleasesPopularPageViewController new] animated:YES];
}
-(void)didFilterPressedForDiscoverOptionsView:(DiscoverOptionsView*)view {
    [self onFilterBarButtonPressed:nil];
}
-(void)didSchedulePressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[WeeklyScheduleController new] animated:YES];
}
-(void)didCollectionsPressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[[CollectionsCollectionViewController alloc] initWithPages:_api_proxy.api->collections().all_collections(anixart::Collection::Sort::YearPopular, 1, 0) axis:UICollectionViewScrollDirectionVertical] animated:YES];
}
-(void)didRandomPressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithRandomRelease] animated:YES];
}

-(void)discoverInterestingView:(DiscoverInterestingView*)interesting_view didSelectInteresting:(anixart::Interesting::Ptr)interesting {
    if (interesting->type == anixart::Interesting::Type::OpenRelease) {
        [self.navigationController setNavigationBarHidden:NO];
        anixart::ReleaseID release_id = static_cast<anixart::ReleaseID>(std::stoll(interesting->action));
        [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:release_id] animated:YES];
    }
}

-(void)didReplyPressedForCommentsTableView:(UITableView *)table_view comment:(anixart::Comment::Ptr)comment {
    [self.navigationController pushViewController:[[CommentRepliesViewController alloc] initWithReplyToComment:comment] animated:YES];
}

@end
