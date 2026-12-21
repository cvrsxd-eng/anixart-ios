//
//  ReleaseCollectionViewCell.m
//  anixart-ios
//
//  Created by Toilettrauma on 16.04.2025.
//

#import <Foundation/Foundation.h>
#import "ReleasesCollectionViewController.h"
#import "LoadableView.h"
#import "AppColor.h"
#import "ReleaseTableViewCell.h"
#import "StringCvt.h"
#import "ReleaseViewController.h"

#import "ProfileListsView.h"

@interface AXDiscussionReleaseCell : UICollectionViewCell
@property(nonatomic,strong) LoadableImageView *poster;
@property(nonatomic,strong) UILabel *heading;
@property(nonatomic,strong) UILabel *meta;
@property(nonatomic,strong) UILabel *comments;
@property(nonatomic,strong) UIImageView *bubble;
@end

@implementation AXDiscussionReleaseCell
-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.contentView.backgroundColor = [AppColorProvider foregroundColor1];
    self.contentView.layer.cornerRadius = 16;
    self.contentView.layer.cornerCurve = kCACornerCurveContinuous;
    _poster = [LoadableImageView new];
    _poster.layer.cornerRadius = 7;
    _poster.clipsToBounds = YES;
    _poster.contentMode = UIViewContentModeScaleAspectFill;
    _poster.backgroundColor = [AppColorProvider foregroundColor2];
    _heading = [UILabel new];
    _heading.numberOfLines = 2;
    _heading.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    _heading.textColor = [AppColorProvider textColor];
    _meta = [UILabel new];
    _comments = [UILabel new];
    for (UILabel *label in @[_meta,_comments]) {
        label.textColor = [AppColorProvider textSecondaryColor];
        label.font = [UIFont systemFontOfSize:14];
    }
    _bubble = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"bubble.left"]];
    _bubble.tintColor = [AppColorProvider textSecondaryColor];
    _bubble.contentMode = UIViewContentModeScaleAspectFit;
    for (UIView *view in @[_poster,_heading,_meta,_bubble,_comments]) [self.contentView addSubview:view];
    return self;
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat height = self.contentView.bounds.size.height;
    CGFloat width = MAX(1,self.contentView.bounds.size.width-88);
    _poster.frame = CGRectMake(12,(height-72)/2,48,72);
    CGFloat lines = MIN(39,ceil([_heading sizeThatFits:CGSizeMake(width,40)].height));
    CGFloat y = floor((height-lines-44)/2);
    _heading.frame = CGRectMake(76,y,width,lines);
    _meta.frame = CGRectMake(76,y+lines+2,width,18);
    _bubble.frame = CGRectMake(76,y+lines+26,15,16);
    _comments.frame = CGRectMake(97,y+lines+25,MAX(1,width-21),18);
}
@end

@interface ReleaseCollectionViewCell ()
@property(nonatomic, retain) LoadableImageView* image_view;
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UILabel* episode_count_label;
@property(nonatomic, retain) UILabel* rating_badge_label;
@property(nonatomic, retain) UILabel* list_status_label;

@end

@interface ReleasesCollectionViewController () <UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDataSourcePrefetching, UICollectionViewDelegateFlowLayout, LoadableViewDelegate>
@property(nonatomic) UICollectionViewScrollDirection axis;
@property(nonatomic, retain) ReleasesPageableDataProvider* data_provider;
@property(nonatomic) NSInteger axis_item_count;
@property(nonatomic) CGSize lastLayoutSize;
@property(nonatomic, retain) LoadableView* loadable_view;
@property(nonatomic, retain) UICollectionView* collection_view;
@property(nonatomic, retain) UILabel* empty_label;
@property(nonatomic, strong) UIButton *configureButton;

@end

@implementation ReleaseCollectionViewCell

+(NSString*)getIdentifier {
    return @"ReleaseCollectionViewCell";
}

-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    
    [self setup];
    [self setupLayout];
    
    return self;
}
-(void)setup {
    _image_view = [LoadableImageView new];
    _image_view.clipsToBounds = YES;
    self.contentView.layoutMargins = UIEdgeInsetsZero;
    _image_view.layer.cornerRadius = 16;
    _image_view.layer.cornerCurve = kCACornerCurveContinuous;
    _image_view.contentMode = UIViewContentModeScaleAspectFill;
    
    _title_label = [UILabel new];
    _title_label.numberOfLines = 2;
    _title_label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    
    _episode_count_label = [UILabel new];
    _episode_count_label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    
    _rating_badge_label = [UILabel new];
    _rating_badge_label.clipsToBounds = YES;
    _rating_badge_label.textAlignment = NSTextAlignmentCenter;
    _rating_badge_label.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner;
    _rating_badge_label.layer.cornerRadius = 9;
    _rating_badge_label.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightBold];
    _rating_badge_label.textColor = UIColor.whiteColor;
    
    _list_status_label = [UILabel new];
    _list_status_label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    _list_status_label.textColor = UIColor.whiteColor;
    _list_status_label.adjustsFontSizeToFitWidth = YES;
    _list_status_label.minimumScaleFactor = 0.8;
    _list_status_label.textAlignment = NSTextAlignmentCenter;
    
    [self.contentView addSubview:_image_view];
    [self.contentView addSubview:_title_label];
    [self.contentView addSubview:_episode_count_label];
    [_image_view addSubview:_rating_badge_label];
    [_image_view addSubview:_list_status_label];
    
    _image_view.translatesAutoresizingMaskIntoConstraints = NO;
    _title_label.translatesAutoresizingMaskIntoConstraints = NO;
    _episode_count_label.translatesAutoresizingMaskIntoConstraints = NO;
    _rating_badge_label.translatesAutoresizingMaskIntoConstraints = NO;
    _list_status_label.translatesAutoresizingMaskIntoConstraints = NO;
    [_image_view setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisVertical];
    [NSLayoutConstraint activateConstraints:@[
        [_image_view.topAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.topAnchor],
        [_image_view.leadingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.leadingAnchor],
        [_image_view.trailingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.trailingAnchor],
        
        [_rating_badge_label.topAnchor constraintGreaterThanOrEqualToAnchor:_image_view.topAnchor],
        [_rating_badge_label.leadingAnchor constraintGreaterThanOrEqualToAnchor:_image_view.leadingAnchor],
        [_rating_badge_label.trailingAnchor constraintEqualToAnchor:_image_view.trailingAnchor],
        [_rating_badge_label.widthAnchor constraintEqualToConstant:40],
        [_rating_badge_label.heightAnchor constraintEqualToConstant:25],
        [_rating_badge_label.bottomAnchor constraintEqualToAnchor:_image_view.bottomAnchor],
        
        [_title_label.topAnchor constraintEqualToAnchor:_image_view.bottomAnchor constant:4],
        [_title_label.heightAnchor constraintEqualToConstant:34],
        [_episode_count_label.heightAnchor constraintEqualToConstant:16],
        [_title_label.leadingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.leadingAnchor],
        [_title_label.trailingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.trailingAnchor],
        
        [_episode_count_label.topAnchor constraintEqualToAnchor:_title_label.bottomAnchor constant:2],
        [_episode_count_label.leadingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.leadingAnchor],
        [_episode_count_label.trailingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.trailingAnchor],
        [_episode_count_label.bottomAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.bottomAnchor],
        
        [_list_status_label.topAnchor constraintEqualToAnchor:_image_view.topAnchor],
        [_list_status_label.leadingAnchor constraintEqualToAnchor:_image_view.leadingAnchor],
        [_list_status_label.trailingAnchor constraintEqualToAnchor:_image_view.trailingAnchor],
        [_list_status_label.bottomAnchor constraintLessThanOrEqualToAnchor:_image_view.bottomAnchor],
    ]];
}
-(void)setupLayout {
    _image_view.backgroundColor = [AppColorProvider foregroundColor1];
    _title_label.textColor = [AppColorProvider textColor];
    _episode_count_label.textColor = [AppColorProvider textSecondaryColor];
}
-(void)layoutSubviews {
    [super layoutSubviews];
}

-(void)setImageUrl:(NSURL*)image_url {
    [_image_view tryLoadImageWithURL:image_url];
}
-(void)setTitle:(NSString*)title {
    _title_label.text = title;
}
-(void)setSetEpisodeCount:(NSString*)episode_count {
    _episode_count_label.text = episode_count;
}
-(void)setRating:(double)rating {
    _rating_badge_label.hidden = !(rating > 0);
    _rating_badge_label.text = [NSString stringWithFormat:@"%.1f", rating];
    _rating_badge_label.backgroundColor = [ReleaseTableViewCell getBadgeColor:rating];
}
-(void)setListStatus:(anixart::Profile::ListStatus)list_status {
    if (list_status == anixart::Profile::ListStatus::NotWatching) {
        _list_status_label.text = nil;
        _list_status_label.backgroundColor = [UIColor clearColor];
        return;
    }
    _list_status_label.text = [ProfileListsView getListStatusName:list_status];
    _list_status_label.backgroundColor = [ProfileListsView getColorForListStatus:list_status];
}

@end

@implementation ReleasesCollectionViewController

-(instancetype)initWithAxis:(UICollectionViewScrollDirection)axis {
    self = [super init];
    
    _axis = axis;
    _axis_item_count = 1;
    
    return self;
}

-(instancetype)initWithPages:(anixart::Pageable<anixart::Release>::UPtr)pages axis:(UICollectionViewScrollDirection)axis {
    self = [super init];
    
    _data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:std::move(pages)];
    _data_provider.delegate = self;
    _axis = axis;
    _axis_item_count = 1;
    
    return self;
}

-(instancetype)initWithReleasesPageableDataProvider:(ReleasesPageableDataProvider*)releases_pageable_data_provider axis:(UICollectionViewScrollDirection)axis {
    self = [super init];
    
    _data_provider = releases_pageable_data_provider;
    _data_provider.delegate = self;
    _axis = axis;
    _axis_item_count = 1;
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
    
    if (_data_provider) {
        [_loadable_view startLoading];
        [_data_provider loadCurrentPageIfNeeded];
    }
}

-(void)setup {
    UICollectionViewFlowLayout* layout = [UICollectionViewFlowLayout new];
    layout.scrollDirection = _axis;
    layout.sectionInset = _axis == UICollectionViewScrollDirectionVertical ?
        UIEdgeInsetsMake(12, 12, 16, 12) : UIEdgeInsetsMake(0, 12, 0, 12);
    if (_discussionRows) layout.sectionInset = UIEdgeInsetsMake(0,16,0,16);
    layout.minimumInteritemSpacing = _discussionRows ? 2 : 10;
    layout.minimumLineSpacing = 12;
    
    _collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    [_collection_view registerClass:ReleaseCollectionViewCell.class forCellWithReuseIdentifier:[ReleaseCollectionViewCell getIdentifier]];
    [_collection_view registerClass:AXDiscussionReleaseCell.class forCellWithReuseIdentifier:@"daily-discussion"];
    _collection_view.dataSource = self;
    _collection_view.delegate = self;
    _collection_view.prefetchDataSource = self;
    
    if (_axis == UICollectionViewScrollDirectionVertical) {
        _collection_view.alwaysBounceVertical = YES;
        _collection_view.refreshControl = [UIRefreshControl new];
        [_collection_view.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    }
    _loadable_view = [LoadableView new];
    _loadable_view.delegate = self;
    
    _empty_label = [UILabel new];
    _empty_label.numberOfLines = 0;
    _empty_label.text = NSLocalizedString(@"app.common.load_empty", "");
    _empty_label.hidden = YES;
    _configureButton.hidden = YES;
    _empty_label.textAlignment = NSTextAlignmentCenter;
    
    [self.view addSubview:_collection_view];
    [self.view addSubview:_loadable_view];
    [self.view addSubview:_empty_label];
    _configureButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _configureButton.hidden = YES;
    _configureButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_configureButton setTitle:@"Настроить" forState:UIControlStateNormal];
    _configureButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _configureButton.tintColor = [AppColorProvider textColor];
    _configureButton.layer.cornerRadius = 21;
    _configureButton.layer.borderWidth = 1;
    _configureButton.layer.borderColor = UIColor.separatorColor.CGColor;
    [_configureButton addTarget:self action:@selector(configureEmptyListPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_configureButton];
    [NSLayoutConstraint activateConstraints:@[
        [_configureButton.centerXAnchor constraintEqualToAnchor:_empty_label.centerXAnchor],
        [_configureButton.topAnchor constraintEqualToAnchor:_empty_label.bottomAnchor constant:20],
        [_configureButton.widthAnchor constraintEqualToConstant:180],
        [_configureButton.heightAnchor constraintEqualToConstant:42]
    ]];
    
    _collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    _empty_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_collection_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_collection_view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_collection_view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_collection_view.widthAnchor constraintEqualToAnchor:self.view.widthAnchor],
        [_collection_view.heightAnchor constraintEqualToAnchor:self.view.heightAnchor],
        [_collection_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
            
        [_loadable_view.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_loadable_view.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        
        [_empty_label.topAnchor constraintGreaterThanOrEqualToAnchor:self.view.topAnchor],
        [_empty_label.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor],
        [_empty_label.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor],
        [_empty_label.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.bottomAnchor],
        [_empty_label.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor multiplier:.83],
        [_empty_label.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_empty_label.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
    ]];
}
-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    _collection_view.backgroundColor = self.view.backgroundColor;
}

-(void)setHeaderView:(UIView*)header_view {
    // TODO
}

-(void)setPages:(anixart::Pageable<anixart::Release>::UPtr)pages {
    [_data_provider setPages:std::move(pages)];
}

-(void)setReleasesPageableDataProvider:(ReleasesPageableDataProvider*)releases_pageable_data_provider {
    _data_provider = releases_pageable_data_provider;
    if (_data_provider) {
        _data_provider.delegate = self;
        [_data_provider loadCurrentPageIfNeeded];
        [self reloadData];
    }
}

-(void)reload {
    [_data_provider reload];
}

-(void)refresh {
    [_data_provider refresh];
}

-(void)reloadData {
    // reload section causes constraints errors
    [_collection_view reloadData];
}

-(void)setAxisItemCount:(NSInteger)axis_item_count {
    _axis_item_count = MAX(1, axis_item_count);
    [_collection_view.collectionViewLayout invalidateLayout];
    [_collection_view reloadData];
}

-(void)collectionView:(UICollectionView*)collection_view prefetchItemsAtIndexPaths:(NSArray<NSIndexPath *>*)index_paths {
    if ([_data_provider isEnd]) {
        return;
    }
    NSUInteger item_count = [_collection_view numberOfItemsInSection:0];
    for (NSIndexPath* index_path in index_paths) {
        if ([index_path row] >= item_count - 1) {
            [_data_provider loadNextPage];
            return;
        }
    }
}

-(NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collection_view {
    return 1;
}

-(NSInteger)collectionView:(UICollectionView *)collection_view numberOfItemsInSection:(NSInteger)section {
    if (!_data_provider) {
        return 0;
    }
    return [_data_provider getItemsCount];
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    anixart::Release::Ptr release = [_data_provider getReleaseAtIndex:index];
    NSURL* image_url = [NSURL URLWithString:TO_NSSTRING(release->image_url)];
    NSString* episode_count = [NSString stringWithFormat:@"%d/%d %@", release->episodes_released, release->episodes_total, NSLocalizedString(@"app.release.episode_count.end", "")];
    
    if (_discussionRows) {
        AXDiscussionReleaseCell *row = [collection_view dequeueReusableCellWithReuseIdentifier:@"daily-discussion" forIndexPath:index_path];
        [row.poster tryLoadImageWithURL:image_url];
        row.heading.text = TO_NSSTRING(release->title_ru);
        int aired = MAX(0,release->episodes_released), total = release->episodes_total;
        NSString *meta = total > aired && aired ? [NSString stringWithFormat:@"%d из %d эп",aired,total] :
            (MAX(aired,total) ? [NSString stringWithFormat:@"%d эп",MAX(aired,total)] : @"Анонс");
        row.meta.text = release->grade > 0 ? [meta stringByAppendingFormat:@"  ·  ★ %.1f",release->grade] : meta;
        int n = MAX(0,release->comment_per_day_count);
        NSString *suffix = n%100 >= 11 && n%100 <= 14 ? @"комментариев" :
            (n%10 == 1 ? @"комментарий" : (n%10 >= 2 && n%10 <= 4 ? @"комментария" : @"комментариев"));
        row.comments.text = [NSString stringWithFormat:@"%d %@",n,suffix];
        [row setNeedsLayout];
        return row;
    }
    ReleaseCollectionViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[ReleaseCollectionViewCell getIdentifier] forIndexPath:index_path];
    [cell setImageUrl:image_url];
    [cell setTitle:TO_NSSTRING(release->title_ru)];
    if (_axis == UICollectionViewScrollDirectionHorizontal) {
        int count = MAX(release->episodes_released,release->episodes_total);
        episode_count = count > 0 ? [NSString stringWithFormat:@"%d эп",count] : @"? эп";
        if (release->grade > 0) episode_count = [episode_count stringByAppendingFormat:@" • %.1f", release->grade];
    }
    [cell setSetEpisodeCount:episode_count];
    [cell setRating:_axis == UICollectionViewScrollDirectionHorizontal ? 0 : release->grade];
    [cell setListStatus:release->profile_list_status];
    return cell;
}
-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewFlowLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    const CGFloat caption = 56;
    UIEdgeInsets safe = collection_view.adjustedContentInset;
    if (_axis == UICollectionViewScrollDirectionHorizontal) {
        CGFloat height = MAX(1, collection_view.bounds.size.height - safe.top - safe.bottom);
        if (_discussionRows) return CGSizeMake(MAX(1,MIN(460,collection_view.bounds.size.width-32)),MAX(1,floor((height-4)/3)));
        return CGSizeMake(MAX(1, MIN(112,floor((height - caption) / 1.5))), MIN(168+caption,height));
    }
    UIEdgeInsets section = collection_view_layout.sectionInset;
    CGFloat available = collection_view.bounds.size.width - safe.left - safe.right - section.left - section.right;
    NSInteger columns = _axis_item_count;
    if (columns == 3) columns = MAX(3, (NSInteger)floor(available / 145));
    CGFloat gaps = collection_view_layout.minimumInteritemSpacing * (columns - 1);
    CGFloat width = MAX(1, floor((available - gaps) / columns));
    return CGSizeMake(width, ceil(width * 1.5) + caption);
}

-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize size = _collection_view.bounds.size;
    if (!CGSizeEqualToSize(_lastLayoutSize, size)) {
        _lastLayoutSize = size;
        [_collection_view.collectionViewLayout invalidateLayout];
    }
}

-(UIContextMenuConfiguration *)collectionView:(UICollectionView *)collection_view contextMenuConfigurationForItemAtIndexPath:(NSIndexPath *)index_path point:(CGPoint)point {
    return [_data_provider getContextMenuConfigurationForItemAtIndex:index_path.row];
}

-(void)collectionView:(UICollectionView *)collection_view didSelectItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    anixart::Release::Ptr release = [_data_provider getReleaseAtIndex:index];
    
    if (!release) return;
    [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:release->id] animated:YES];
}

-(void)configureEmptyListPressed {
    if (_data_provider.configureEmptyList) _data_provider.configureEmptyList();
}
-(void)didUpdateDataForPageableDataProvider:(PageableDataProvider*)pageable_data_provider {
    _empty_label.hidden = YES;
    _configureButton.hidden = YES;
    [self reloadData];
}

-(void)pageableDataProvider:(PageableDataProvider*)pageable_data_provider didLoadPageAtIndex:(NSInteger)page_index {
    [_collection_view.refreshControl endRefreshing];
    if (![_data_provider getItemsCount]) _empty_label.attributedText = [_data_provider emptyMessage];
    [_loadable_view endLoading];
    _empty_label.hidden = [_data_provider getItemsCount] != 0;
    _configureButton.hidden = _empty_label.hidden || !_data_provider.configureEmptyList;
    [self reloadData];
}

-(void)pageableDataProvider:(PageableDataProvider*)provider didFailPageAtIndex:(NSInteger)page {
    [_collection_view.refreshControl endRefreshing];
    _empty_label.hidden = YES;
    _configureButton.hidden = YES;
    [_loadable_view endLoadingWithErrored:YES];
}

-(void)didReloadForLoadableView:(LoadableView*)view {
    [view startLoading];
    [self refresh];
}

@end
