//
//  ReleasesPageableDataProvider.m
//  anixart-ios
//
//  Created by Toilettrauma on 20.04.2025.
//

#import <Foundation/Foundation.h>
#import "ReleasesPageableDataProvider.h"
#import "ProfileListsView.h"
#import "StringCvt.h"

@interface ReleasesPageableDataProvider () {
    anixart::Pageable<anixart::Release>::Ptr _pages;
    BOOL _loading;
    BOOL _refreshPending;
    BOOL _discardPending;
    std::vector<anixart::Release::Ptr> _releases;
}
@property(nonatomic, readonly) BOOL is_needed_first_load;

@end

@implementation ReleasesPageableDataProvider
-(NSAttributedString*)emptyMessage {
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.alignment = NSTextAlignmentCenter;
    style.lineSpacing = 4;
    NSString *title = _emptyHint.length ? @"Ой, а тут ничего нет!" : NSLocalizedString(@"app.common.load_empty", @"");
    NSMutableAttributedString *message = [[NSMutableAttributedString alloc] initWithString:title attributes:@{
        NSFontAttributeName:[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold],
        NSForegroundColorAttributeName:UIColor.labelColor, NSParagraphStyleAttributeName:style
    }];
    if (_emptyHint.length) [message appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:_emptyHint] attributes:@{
        NSFontAttributeName:[UIFont systemFontOfSize:16], NSForegroundColorAttributeName:UIColor.secondaryLabelColor,
        NSParagraphStyleAttributeName:style
    }]];
    return message;
}


+(NSString*)getSeasonNameFor:(anixart::Release::Season)season {
    switch (season) {
        case anixart::Release::Season::Winter:
            return NSLocalizedString(@"app.release.season.winter", "");
        case anixart::Release::Season::Spring:
            return NSLocalizedString(@"app.release.season.spring", "");
        case anixart::Release::Season::Summer:
            return NSLocalizedString(@"app.release.season.summer", "");
        case anixart::Release::Season::Fall:
            return NSLocalizedString(@"app.release.season.fall", "");
        default:
            return NSLocalizedString(@"app.release.season.unknown", "");
    }
}

+(NSString*)getCategoryNameFor:(anixart::Release::Category)category {
    switch (category) {
        case anixart::Release::Category::Series:
            return NSLocalizedString(@"app.release.category.series", "");
        case anixart::Release::Category::Movies:
            return NSLocalizedString(@"app.release.category.movies", "");
        case anixart::Release::Category::Ova:
            return NSLocalizedString(@"app.release.category.ova", "");
        default:
            return NSLocalizedString(@"app.release.category.unknown", "");
    }
}

+(NSString*)getStatusNameFor:(anixart::Release::Status)status {
    switch (status) {
        case anixart::Release::Status::Finished:
            return NSLocalizedString(@"app.release.status.finished", "");
        case anixart::Release::Status::Ongoing:
            return NSLocalizedString(@"app.release.status.ongoing", "");
        case anixart::Release::Status::Upcoming:
            return NSLocalizedString(@"app.release.status.upcoming", "");
        default:
            return NSLocalizedString(@"app.release.status.unknown", "");
    }
}

+(NSString*)getAgeRatingNameFor:(anixart::Release::AgeRating)age_rating {
    switch (age_rating) {
        case anixart::Release::AgeRating::G:
            return NSLocalizedString(@"app.release.age_rating.g", "");
        case anixart::Release::AgeRating::PG6:
            return NSLocalizedString(@"app.release.age_rating.pg6", "");
        case anixart::Release::AgeRating::PG12:
            return NSLocalizedString(@"app.release.age_rating.pg12", "");
        case anixart::Release::AgeRating::R16:
            return NSLocalizedString(@"app.release.age_rating.r16", "");
        case anixart::Release::AgeRating::R18:
            return NSLocalizedString(@"app.release.age_rating.r18", "");
        default:
            return NSLocalizedString(@"app.release.age_rating.unknown", "");
    }
}

-(instancetype)initWithPages:(anixart::Pageable<anixart::Release>::UPtr)pages {
    self = [super init];
    
    _pages = std::move(pages);
    _is_needed_first_load = static_cast<bool>(_pages);
    
    return self;
}

-(instancetype)initWithPages:(anixart::Pageable<anixart::Release>::UPtr)pages initialReleases:(std::vector<anixart::Release::Ptr>)releases {
    self = [self initWithPages:std::move(pages)];
    
    _releases = std::move(releases);
    
    return self;
}

-(void)clear {
    _discardPending = _loading;
    _refreshPending = NO;
    _releases.clear();
    [self callDelegateDidUpdate];
}

-(void)reload {
    _releases.clear();
    [self callDelegateDidUpdate];
    [self loadPageAtIndex:0];
}

-(void)refresh {
    [self loadPageAtIndex:0];
}

-(void)setPages:(anixart::Pageable<anixart::Release>::UPtr)pages {
    _releases.clear();
    _pages = std::move(pages);
    _loading = NO;
    _refreshPending = NO;
    _discardPending = NO;
    [self callDelegateDidUpdate];
    [self loadCurrentPage];
}

-(BOOL)isEnd {
    if (!_pages || _loading) {
        return YES;
    }
    return _pages->is_end();
}

-(size_t)getItemsCount {
    return _releases.size();
}

-(anixart::Release::Ptr)getReleaseAtIndex:(NSInteger)index {
    if (index >= _releases.size()) {
        // wtf
        return nullptr;
    }
    return _releases[index];
}

// A search can replace the paginator while its previous network request is running.
// Retain each request's paginator and only publish results for the current one.
-(void)fetchPage:(int32_t)index append:(BOOL)append {
    auto pages = _pages;
    if (!pages) {
        [self callDelegateDidLoadPageAtIndex:0];
        return;
    }
    if (_loading) {
        if (!append) _refreshPending = YES;
        return;
    }
    _loading = YES;
    _is_needed_first_load = NO;
    __block std::vector<anixart::Release::Ptr> items;
    [self.api_proxy asyncCall:^BOOL(anixart::Api* api) {
        if (!append) items = pages->go(index);
        else if (index < 0) items = pages->get();
        else items = pages->next();
        return NO;
    } completion:^(BOOL failed) {
        if (self->_pages != pages) return;
        self->_loading = NO;
        BOOL discard = self->_discardPending;
        self->_discardPending = NO;
        if (self->_refreshPending) {
            self->_refreshPending = NO;
            [self refresh];
            return;
        }
        if (discard) return;
        if (failed) {
            [self callDelegateDidFailPageAtIndex:pages->get_current_page()];
            return;
        }
        if (append) self->_releases.insert(self->_releases.end(), items.begin(), items.end());
        else self->_releases = std::move(items);
        if (self.countChanged) self.countChanged((NSInteger)pages->get_total_count());
        [self callDelegateDidLoadPageAtIndex:pages->get_current_page()];
    }];
}

-(void)loadCurrentPage {
    [self fetchPage:-1 append:YES];
}

-(void)loadCurrentPageIfNeeded {
    if (_loading) return;
    if (_is_needed_first_load) [self loadCurrentPage];
    else [self callDelegateDidLoadPageAtIndex:(_pages ? _pages->get_current_page() : 0)];
}

-(void)loadNextPage {
    if (![self isEnd]) [self fetchPage:(_pages->get_current_page() + 1) append:YES];
}

-(void)loadPageAtIndex:(NSInteger)index {
    [self fetchPage:static_cast<int32_t>(index) append:NO];
}

-(UIAction*)makeContextMenuAction:(anixart::Profile::ListStatus)list_status toRelease:(anixart::Release::Ptr)release {
    UIImage* image = list_status == release->profile_list_status ? [UIImage systemImageNamed:@"checkmark"] : nil;
    return [UIAction actionWithTitle:[ProfileListsView getListStatusName:list_status] image:image identifier:nil handler:^(UIAction* action) {
        [self onAddListContextMenu:list_status withRelease:release];
    }];
}

-(UIContextMenuConfiguration *)getContextMenuConfigurationForItemAtIndex:(NSInteger)index {
    UIMenu *menu = [self menuAtIndex:index];
    if (!menu) return nil;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^(NSArray *suggestions) {
        return menu;
    }];
}
-(UIMenu*)menuAtIndex:(NSInteger)index {
    if (index >= _releases.size()) {
        return nil;
    }
    anixart::Release::Ptr release = _releases[index];
    
    UIMenu* list_menu = [UIMenu menuWithTitle:NSLocalizedString(@"app.release.list_status.add", "") image:[UIImage systemImageNamed:@"line.3.horizontal"] identifier:nil options:0 children:@[
        [self makeContextMenuAction:anixart::Profile::ListStatus::NotWatching toRelease:release],
        [self makeContextMenuAction:anixart::Profile::ListStatus::Watching toRelease:release],
        [self makeContextMenuAction:anixart::Profile::ListStatus::Plan toRelease:release],
        [self makeContextMenuAction:anixart::Profile::ListStatus::Watched toRelease:release],
        [self makeContextMenuAction:anixart::Profile::ListStatus::HoldOn toRelease:release],
        [self makeContextMenuAction:anixart::Profile::ListStatus::Dropped toRelease:release]
    ]];
    UIAction* bookmark_action;
    if (release->is_favorite) {
        bookmark_action = [UIAction actionWithTitle:NSLocalizedString(@"app.release.bookmark.remove", "") image:[UIImage systemImageNamed:@"bookmark.slash"] identifier:nil handler:^(UIAction* action){
            [self onBookmarkContextMenu:NO withRelease:release];
        }];
    } else {
        bookmark_action = [UIAction actionWithTitle:NSLocalizedString(@"app.release.bookmark.add", "") image:[UIImage systemImageNamed:@"bookmark"] identifier:nil handler:^(UIAction* action){
            [self onBookmarkContextMenu:YES withRelease:release];
        }];
    }
    
    UIMenu* copy_menu = [UIMenu menuWithTitle:NSLocalizedString(@"app.release.copy", "") image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil options:0 children:@[
        [UIAction actionWithTitle:NSLocalizedString(@"app.release.copy_title", "") image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction* action) {
            [self onCopyTitleContextMenuWithRelease:release];
        }],
        [UIAction actionWithTitle:NSLocalizedString(@"app.release.copy_orig_title", "") image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction* action) {
            [self onCopyOrigTitleContextMenuWithRelease:release];
        }],
        [UIAction actionWithTitle:NSLocalizedString(@"app.release.copy_alt_title", "") image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction* action) {
            [self onCopyAltTitleContextMenuWithRelease:release];
        }],
    ]];
    
    return [UIMenu menuWithChildren:@[bookmark_action, list_menu, copy_menu]];
}

-(void)onAddListContextMenu:(anixart::Profile::ListStatus)list_status withRelease:(anixart::Release::Ptr)release {
    [self.api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        api->releases().add_release_to_profile_list(release->id, list_status);
        return YES;
    } withUICompletion:^{
        // possible violation
        release->profile_list_status = list_status;
        [self callDelegateDidUpdate];
    }];
}

-(void)onBookmarkContextMenu:(BOOL)bookmarked withRelease:(anixart::Release::Ptr)release {
    [self.api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        if (bookmarked) {
            api->releases().add_release_to_favorites(release->id);
        } else {
            api->releases().remove_release_from_favorites(release->id);
        }
        return YES;
    } withUICompletion:^{
        // possible violation
        release->is_favorite = bookmarked;
        [self callDelegateDidUpdate];
    }];
}

-(void)onCopyTitleContextMenuWithRelease:(anixart::Release::Ptr)release {
    UIPasteboard* pasteboard = [UIPasteboard generalPasteboard];
    pasteboard.string = TO_NSSTRING(release->title_ru);
}

-(void)onCopyOrigTitleContextMenuWithRelease:(anixart::Release::Ptr)release {
    UIPasteboard* pasteboard = [UIPasteboard generalPasteboard];
    pasteboard.string = TO_NSSTRING(release->title_original);
}

-(void)onCopyAltTitleContextMenuWithRelease:(anixart::Release::Ptr)release {
    UIPasteboard* pasteboard = [UIPasteboard generalPasteboard];
    pasteboard.string = TO_NSSTRING(release->title_alt);
}


@end
