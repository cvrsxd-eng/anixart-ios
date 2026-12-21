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
    _image_view.layer.cornerRadius = 12;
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
    layout.minimumInteritemSpacing = 10;
    layout.minimumLineSpacing = 12;
    
    _collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    [_collection_view registerClass:ReleaseCollectionViewCell.class forCellWithReuseIdentifier:[ReleaseCollectionViewCell getIdentifier]];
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
    _empty_label.textAlignment = NSTextAlignmentCenter;
    
    [self.view addSubview:_collection_view];
    [self.view addSubview:_loadable_view];
    [self.view addSubview:_empty_label];
    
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
    ReleaseCollectionViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[ReleaseCollectionViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = index_path.row;
    anixart::Release::Ptr release = [_data_provider getReleaseAtIndex:index];
    NSURL* image_url = [NSURL URLWithString:TO_NSSTRING(release->image_url)];
    NSString* episode_count = [NSString stringWithFormat:@"%d/%d %@", release->episodes_released, release->episodes_total, NSLocalizedString(@"app.release.episode_count.end", "")];
    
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
        return CGSizeMake(MAX(1, floor((height - caption) / 1.5)), height);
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

-(void)didUpdateDataForPageableDataProvider:(PageableDataProvider*)pageable_data_provider {
    _empty_label.hidden = YES;
    [self reloadData];
}

-(void)pageableDataProvider:(PageableDataProvider*)pageable_data_provider didLoadPageAtIndex:(NSInteger)page_index {
    [_collection_view.refreshControl endRefreshing];
    if (![_data_provider getItemsCount]) _empty_label.attributedText = [_data_provider emptyMessage];
    [_loadable_view endLoading];
    _empty_label.hidden = [_data_provider getItemsCount] != 0;
    [self reloadData];
}

-(void)pageableDataProvider:(PageableDataProvider*)provider didFailPageAtIndex:(NSInteger)page {
    [_collection_view.refreshControl endRefreshing];
    _empty_label.hidden = YES;
    [_loadable_view endLoadingWithErrored:YES];
}

-(void)didReloadForLoadableView:(LoadableView*)view {
    [view startLoading];
    [self refresh];
}

@end
