//
//  SegmentedPageViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 11.04.2025.
//

#import <Foundation/Foundation.h>
#import "SegmentedPageViewController.h"
#import "AppColor.h"

@interface SegmentedPageViewController () <UIPageViewControllerDataSource, UIPageViewControllerDelegate>
@property(nonatomic, strong) UIScrollView *strip;
@property(nonatomic, strong) UIStackView *tabs;
@property(nonatomic, strong) UIView *indicator;
@property(nonatomic, strong) UIPageViewController *pager;
@property(nonatomic, copy) NSArray<UIViewController*> *pages;
@property(nonatomic, copy) NSArray<NSString*> *titles;
@property(nonatomic, readwrite) NSInteger current_page_index;
@property(nonatomic) CGFloat previousWidth;
@end

@implementation SegmentedPageViewController

-(void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    _strip = [UIScrollView new];
    _strip.showsHorizontalScrollIndicator = NO;
    _strip.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _strip.backgroundColor = [AppColorProvider foregroundColor1];
    _strip.layer.cornerRadius = 20;
    _strip.clipsToBounds = YES;
    _tabs = [UIStackView new];
    _tabs.distribution = UIStackViewDistributionFillProportionally;
    _indicator = [UIView new];
    _indicator.backgroundColor = [AppColorProvider selectionSurface];
    _indicator.layer.cornerRadius = 1.5;
    _indicator.userInteractionEnabled = NO;
    _pager = [[UIPageViewController alloc] initWithTransitionStyle:UIPageViewControllerTransitionStyleScroll
        navigationOrientation:UIPageViewControllerNavigationOrientationHorizontal options:nil];
    _pager.delegate = self;
    _pager.dataSource = self;
    [self addChildViewController:_pager];
    [self.view addSubview:_strip];
    [_strip addSubview:_tabs];
    [_strip insertSubview:_indicator belowSubview:_tabs];
    if (_leadingButton) {
        [self.view addSubview:_leadingButton];
        _leadingButton.translatesAutoresizingMaskIntoConstraints = NO;
        _leadingButton.tintColor = [AppColorProvider textSecondaryColor];
        [NSLayoutConstraint activateConstraints:@[
            [_leadingButton.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:12],
            [_leadingButton.centerYAnchor constraintEqualToAnchor:_strip.centerYAnchor],
            [_leadingButton.widthAnchor constraintEqualToConstant:44],
            [_leadingButton.heightAnchor constraintEqualToConstant:44]
        ]];
    }
    [self.view addSubview:_pager.view];
    _strip.translatesAutoresizingMaskIntoConstraints = NO;
    _tabs.translatesAutoresizingMaskIntoConstraints = NO;
    _pager.view.translatesAutoresizingMaskIntoConstraints = NO;
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    UILayoutGuide *content = _strip.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_strip.topAnchor constraintEqualToAnchor:safe.topAnchor constant:6],
        [_strip.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:(_leadingButton ? 56 : 16)],
        [_strip.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [_strip.heightAnchor constraintGreaterThanOrEqualToConstant:40],
        [_tabs.topAnchor constraintEqualToAnchor:content.topAnchor],
        [_tabs.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [_tabs.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [_tabs.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [_tabs.heightAnchor constraintEqualToAnchor:_strip.frameLayoutGuide.heightAnchor],
        [_tabs.widthAnchor constraintGreaterThanOrEqualToAnchor:_strip.frameLayoutGuide.widthAnchor],
        [_pager.view.topAnchor constraintEqualToAnchor:_strip.bottomAnchor constant:6],
        [_pager.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_pager.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_pager.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [_pager didMoveToParentViewController:self];
    [self rebuildTabs];
    [self displayFirstPage];
}

-(void)setPageViewControllers:(NSArray<UIViewController*>*)pages {
    _pages = [pages copy];
    _current_page_index = 0;
    if (_pager) [self displayFirstPage];
}

-(void)displayFirstPage {
    if (!_pages.count) return;
    [_pager setViewControllers:@[_pages.firstObject] direction:UIPageViewControllerNavigationDirectionForward animated:NO completion:nil];
    [self updateSelection:NO];
}

-(void)setSegmentTitles:(NSArray<NSString*>*)titles {
    _titles = [titles copy];
    if (_tabs) [self rebuildTabs];
}

-(void)rebuildTabs {
    for (UIView *view in _tabs.arrangedSubviews) [view removeFromSuperview];
    for (NSString *title in _titles) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = _tabs.arrangedSubviews.count;
        button.contentEdgeInsets = UIEdgeInsetsMake(9, 17, 9, 17);
        UIFont *font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        button.titleLabel.font = [[UIFontMetrics defaultMetrics] scaledFontForFont:font];
        button.titleLabel.adjustsFontForContentSizeCategory = YES;
        [button setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [button setTitle:title forState:UIControlStateNormal];
        [button setTitleColor:[AppColorProvider textSecondaryColor] forState:UIControlStateNormal];
        [button setTitleColor:[AppColorProvider primaryColor] forState:UIControlStateSelected];
        [button addTarget:self action:@selector(selectTab:) forControlEvents:UIControlEventTouchUpInside];
        [_tabs addArrangedSubview:button];
    }
    _previousWidth = 0;
    [self updateSelection:NO];
}

-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = _tabs.bounds.size.width;
    if (width != _previousWidth || _strip.layer.cornerRadius != _strip.bounds.size.height / 2) {
        _strip.layer.cornerRadius = _strip.bounds.size.height / 2;
        _previousWidth = width;
        [self updateSelection:NO];
    }
}

-(void)updateSelection:(BOOL)animated {
    if (_current_page_index < 0 || _current_page_index >= _tabs.arrangedSubviews.count) return;
    for (UIButton *button in _tabs.arrangedSubviews) button.selected = button.tag == _current_page_index;
    UIView *active = _tabs.arrangedSubviews[_current_page_index];
    CGFloat width = _strip.bounds.size.width;
    CGFloat limit = MAX(0, _tabs.bounds.size.width - width);
    CGFloat offset = MIN(limit, MAX(0, CGRectGetMidX(active.frame) - width / 2));
    CGRect line = CGRectInset(active.frame, 4, 4);
    if (line.size.width <= 0 || line.size.height <= 0) return;
    _indicator.layer.cornerRadius = line.size.height / 2;
    [UIView animateWithDuration:animated ? 0.22 : 0 animations:^{ self.indicator.frame = line; }];
    [_strip setContentOffset:CGPointMake(offset, 0) animated:animated];
}

-(void)selectTab:(UIButton*)sender {
    NSInteger index = sender.tag;
    if (index == _current_page_index || index >= _pages.count || !_tabs.userInteractionEnabled) return;
    UIPageViewControllerNavigationDirection direction = index > _current_page_index ?
        UIPageViewControllerNavigationDirectionForward : UIPageViewControllerNavigationDirectionReverse;
    _tabs.userInteractionEnabled = NO;
    _pager.view.userInteractionEnabled = NO;
    _current_page_index = index;
    [self updateSelection:YES];
    [_pager setViewControllers:@[_pages[index]] direction:direction animated:YES completion:^(BOOL finished) {
        self.pager.view.userInteractionEnabled = YES;
        [self syncVisiblePage];
    }];
}

-(void)syncVisiblePage {
    _tabs.userInteractionEnabled = YES;
    UIViewController *visible = _pager.viewControllers.firstObject;
    if (!visible) return;
    NSUInteger index = [_pages indexOfObjectIdenticalTo:visible];
    if (index == NSNotFound) return;
    _current_page_index = index;
    [self updateSelection:YES];
}

-(UIViewController*)pageViewController:(UIPageViewController*)pager viewControllerBeforeViewController:(UIViewController*)page {
    NSUInteger i = [_pages indexOfObjectIdenticalTo:page];
    return i != NSNotFound && i > 0 ? _pages[i - 1] : nil;
}
-(UIViewController*)pageViewController:(UIPageViewController*)pager viewControllerAfterViewController:(UIViewController*)page {
    NSUInteger i = [_pages indexOfObjectIdenticalTo:page];
    return i != NSNotFound && i + 1 < _pages.count ? _pages[i + 1] : nil;
}
-(void)pageViewController:(UIPageViewController*)pager willTransitionToViewControllers:(NSArray*)pending {
    _tabs.userInteractionEnabled = NO;
}
-(void)pageViewController:(UIPageViewController*)pager didFinishAnimating:(BOOL)finished
    previousViewControllers:(NSArray*)previous transitionCompleted:(BOOL)completed {
    [self syncVisiblePage];
}
@end
