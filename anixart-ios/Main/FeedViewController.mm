#import "FeedViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "LoadableView.h"
#import "TimeCvt.h"

@interface FeedPost : NSObject
@property(nonatomic, copy) NSString *author;
@property(nonatomic, strong) NSURL *avatar;
@property(nonatomic, strong) NSDate *date;
@property(nonatomic) int64_t channelID;
@property(nonatomic) NSInteger score;
@property(nonatomic) NSInteger reposts;
@property(nonatomic) int64_t articleID;
@property(nonatomic) BOOL subscribed;
@property(nonatomic, copy) NSString *body;
@property(nonatomic, copy) NSArray<NSURL*> *media;
@end
@implementation FeedPost
@end

static NSString *FeedString(const std::string& value) {
    return [NSString stringWithUTF8String:value.c_str()] ?: @"";
}

@interface AXDiscussion : UITableViewController
@property(nonatomic) int64_t articleID;
@property(nonatomic) int64_t parentID;
@end

@implementation AXDiscussion {
    NSMutableArray<NSDictionary*> *_rows;
    NSMutableSet<NSNumber*> *_revealed;
    UIButton *_footer;
    BOOL _busy, _done;
    int32_t _page;
    NSString *_draft;
}
-(void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.parentID ? @"Ответы" : @"Комментарии";
    _rows = [NSMutableArray array];
    _revealed = [NSMutableSet set];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 96;
    self.tableView.backgroundColor = [AppColorProvider backgroundColor];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Написать" style:UIBarButtonItemStylePlain target:self action:@selector(compose)];
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(reloadDiscussion) forControlEvents:UIControlEventValueChanged];
    _footer = [UIButton buttonWithType:UIButtonTypeSystem];
    _footer.frame = CGRectMake(0,0,self.view.bounds.size.width,60);
    [_footer addTarget:self action:@selector(loadNextComments) forControlEvents:UIControlEventTouchUpInside];
    self.tableView.tableFooterView = _footer;
    [self reloadDiscussion];
}
-(void)reloadDiscussion {
    if (_busy) { [self.refreshControl endRefreshing]; return; }
    _page = 0;
    _done = NO;
    [self loadNextComments];
}
-(void)loadNextComments {
    if (_busy || _done) return;
    _busy = YES;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    _footer.enabled = NO;
    [_footer setTitle:@"Загрузка…" forState:UIControlStateNormal];
    const int32_t page = _page;
    const auto article = anixart::ArticleID(self.articleID);
    const int64_t parent = self.parentID;
    NSMutableArray *incoming = [NSMutableArray array];
    __block BOOL last = NO;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        using namespace anixart;
        Pageable<Comment>::UPtr pages;
        if (parent) pages = api->articles().get_article_comment_replies(CommentID(parent),Comment::Sort::Newest,page);
        else pages = api->articles().get_article_comments(article,Comment::Sort::Newest,page);
        if (!pages) return YES;
        auto list = pages->get();
        last = list.empty() || pages->is_end();
        for (auto item : list) {
            if (!item || item->is_deleted) continue;
            [incoming addObject:@{@"id":@(static_cast<int64_t>(item->id)),
                @"author":item->author ? FeedString(item->author->username) : @"Пользователь",
                @"message":FeedString(item->message),@"spoiler":@(item->is_spoiler),
                @"count":@(item->reply_count),@"score":@(item->vote_count)}];
        }
        return NO;
    } completion:^(BOOL failed) {
        self->_busy = NO;
        self.navigationItem.rightBarButtonItem.enabled = YES;
        [self.refreshControl endRefreshing];
        if (!failed) {
            if (!page) [self->_rows removeAllObjects];
            NSMutableSet *ids = [NSMutableSet setWithArray:[self->_rows valueForKey:@"id"]];
            for (NSDictionary *row in incoming) {
                if ([ids containsObject:row[@"id"]]) continue;
                [ids addObject:row[@"id"]];
                [self->_rows addObject:row];
            }
            self->_page = page + 1;
            self->_done = last;
            [self.tableView reloadData];
        }
        self->_footer.enabled = !self->_done;
        NSString *title = failed ? @"Повторить загрузку" : !self->_done ? @"Показать ещё" : self->_rows.count ? @"" : @"Пока нет комментариев";
        [self->_footer setTitle:title forState:UIControlStateNormal];
    }];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return _rows.count; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    NSDictionary *entry = _rows[path.row];
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"discussion"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"discussion"];
    cell.backgroundColor = [AppColorProvider foregroundColor1];
    cell.textLabel.textColor = [AppColorProvider textSecondaryColor];
    cell.detailTextLabel.textColor = [AppColorProvider textColor];
    cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.detailTextLabel.numberOfLines = 0;
    cell.textLabel.numberOfLines = 2;
    BOOL mask = [entry[@"spoiler"] boolValue] && ![_revealed containsObject:entry[@"id"]];
    NSString *replies = self.parentID ? @"" : [NSString stringWithFormat:@"  ·  Ответы %@",entry[@"count"]];
    cell.textLabel.text = [NSString stringWithFormat:@"%@  ·  ★ %@%@",entry[@"author"],entry[@"score"],replies];
    cell.detailTextLabel.text = mask ? @"Спойлер · Нажмите, чтобы открыть" : entry[@"message"];
    cell.accessoryType = self.parentID || mask ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)path {
    [table deselectRowAtIndexPath:path animated:YES];
    NSDictionary *entry = _rows[path.row];
    if ([entry[@"spoiler"] boolValue] && ![_revealed containsObject:entry[@"id"]]) {
        [_revealed addObject:entry[@"id"]];
        [table reloadRowsAtIndexPaths:@[path] withRowAnimation:UITableViewRowAnimationFade];
    } else if (!self.parentID) {
        AXDiscussion *thread = [[AXDiscussion alloc] initWithStyle:UITableViewStyleInsetGrouped];
        thread.articleID = self.articleID;
        thread.parentID = [entry[@"id"] longLongValue];
        [self.navigationController pushViewController:thread animated:YES];
    }
}
-(void)compose {
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:self.parentID ? @"Ответить" : @"Комментарий" message:@"Сообщение будет видно другим пользователям." preferredStyle:UIAlertControllerStyleAlert];
    NSString *draft = _draft;
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) { field.placeholder = @"Текст"; field.text = draft; }];
    UITextField *field = editor.textFields.firstObject;
    for (NSNumber *spoiler in @[@NO,@YES]) {
        [editor addAction:[UIAlertAction actionWithTitle:spoiler.boolValue ? @"Отправить как спойлер" : @"Отправить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            NSString *text = [field.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (text.length) [self sendComment:text spoiler:spoiler.boolValue];
        }]];
    }
    [editor addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}
-(void)sendComment:(NSString*)text spoiler:(BOOL)spoiler {
    _busy = YES;
    _draft = text;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    const int64_t parent = self.parentID, article = self.articleID;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        anixart::requests::CommentAddRequest request{};
        request.message = text.UTF8String;
        request.is_spoiler = spoiler;
        if (parent) request.parent_comment_id = anixart::CommentID(parent);
        return !api->articles().add_article_comments(anixart::ArticleID(article),request);
    } completion:^(BOOL failed) {
        self.navigationItem.rightBarButtonItem.enabled = YES;
        self->_busy = NO;
        if (!failed) { self->_draft = nil; [self reloadDiscussion]; return; }
        UIAlertController *error = [UIAlertController alertControllerWithTitle:@"Не удалось подтвердить отправку" message:@"Обновите список перед повторной отправкой. Черновик сохранён до выхода из обсуждения." preferredStyle:UIAlertControllerStyleAlert];
        [error addAction:[UIAlertAction actionWithTitle:@"Закрыть" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:error animated:YES completion:nil];
    }];
}
@end

static FeedPost *ReadPost(const anixart::Article::Ptr& article) {
    using namespace anixart;
    if (!article || article->is_deleted) return nil;
    FeedPost *post = [FeedPost new];
    post.articleID = static_cast<int64_t>(article->id);
    post.score = article->vote_count;
    post.reposts = article->repost_count;
    post.author = article->channel ? FeedString(article->channel->title) :
                  article->author ? FeedString(article->author->username) : @"Anixart";
    post.date = anix_time_point_to_nsdate(article->creation_date);
    if (article->channel) {
        post.avatar = [NSURL URLWithString:FeedString(article->channel->avatar_url)];
        post.channelID = static_cast<int64_t>(article->channel->id);
        post.subscribed = article->channel->is_subscribed;
    } else if (article->author) {
        post.avatar = [NSURL URLWithString:FeedString(article->author->avatar_url)];
    }
    NSMutableArray *lines = [NSMutableArray array];
    NSMutableArray *images = [NSMutableArray array];
    for (auto source : {article, article->repost_article}) {
        if (!source || source->is_deleted || !source->payload) continue;
        for (const auto& block : source->payload->blocks) {
            if (auto p = boost::get<ArticleHeaderBlock::Ptr>(&block); p && *p)
                [lines addObject:FeedString((*p)->text)];
            else if (auto p = boost::get<ArticleParagraphBlock::Ptr>(&block); p && *p)
                [lines addObject:FeedString((*p)->text)];
            else if (auto p = boost::get<ArticleQuoteBlock::Ptr>(&block); p && *p)
                [lines addObject:[NSString stringWithFormat:@"«%@»", FeedString((*p)->text)]];
            else if (auto p = boost::get<ArticleListBlock::Ptr>(&block); p && *p) {
                for (auto& item : (*p)->items)
                    [lines addObject:[@"• " stringByAppendingString:FeedString(item)]];
            } else if (auto p = boost::get<ArticleEmbedBlock::Ptr>(&block); p && *p) {
                [lines addObject:FeedString((*p)->title)];
                [lines addObject:FeedString((*p)->url)];
            } else if (auto p = boost::get<ArticleMediaBlock::Ptr>(&block); p && *p) {
                for (auto& item : (*p)->items) {
                    if (!item) continue;
                    NSURL *url = [NSURL URLWithString:FeedString(item->url)];
                    if ([url.scheme.lowercaseString isEqualToString:@"https"]) [images addObject:url];
                }
            }
        }
    }
    post.body = [[lines componentsJoinedByString:@"\n\n"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    post.media = images;
    return post.body.length || images.count ? post : nil;
}

static LoadableImageView *FeedImage(UIViewContentMode mode) {
    LoadableImageView *view = [LoadableImageView new];
    view.contentMode = mode;
    view.clipsToBounds = YES;
    view.layer.cornerRadius = 12;
    NSLayoutConstraint *ratio = [view.heightAnchor constraintEqualToAnchor:view.widthAnchor multiplier:0.60];
    ratio.priority = UILayoutPriorityDefaultHigh;
    ratio.active = YES;
    [view setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisVertical];
    return view;
}

@interface FeedCell : UITableViewCell
@property(nonatomic, strong) UILabel *author;
@property(nonatomic, strong) UILabel *dateLabel;
@property(nonatomic, strong) LoadableImageView *avatar;
@property(nonatomic, strong) UIButton *follow;
@property(nonatomic, copy) void (^onFollow)(void);
@property(nonatomic, strong) UILabel *summary;
@property(nonatomic, strong) LoadableImageView *cover;
@property(nonatomic, strong) UIButton *comments;
@property(nonatomic, strong) UILabel *stats;
@property(nonatomic, copy) void (^openComments)(void);
@end
@implementation FeedCell
-(void)commentsPressed { if (_openComments) _openComments(); }
-(void)followPressed {
    if (self.onFollow) self.onFollow();
}
-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString*)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (!self) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    UIView *card = [UIView new];
    card.backgroundColor = [AppColorProvider backgroundColor];
    card.layer.cornerRadius = 22;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layoutMargins = UIEdgeInsetsMake(16,16,6,16);
    [self.contentView addSubview:card];
    [NSLayoutConstraint activateConstraints:@[
        [card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
        [card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
        [card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
        [card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-8]
    ]];
    _author = [UILabel new];
    _author.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    _author.textColor = [AppColorProvider textColor];
    _dateLabel = [UILabel new];
    _dateLabel.textColor = [AppColorProvider textSecondaryColor];
    _dateLabel.font = [UIFont systemFontOfSize:12];
    _avatar = [LoadableImageView new];
    _avatar.clipsToBounds = YES;
    _avatar.layer.cornerRadius = 18;
    _avatar.contentMode = UIViewContentModeScaleAspectFill;
    _avatar.backgroundColor = [AppColorProvider foregroundColor2];
    [_avatar.widthAnchor constraintEqualToConstant:36].active = YES;
    [_avatar.heightAnchor constraintEqualToConstant:36].active = YES;
    _follow = [UIButton buttonWithType:UIButtonTypeSystem];
    _follow.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    _follow.contentEdgeInsets = UIEdgeInsetsMake(9,10,9,10);
    _follow.layer.cornerRadius = 12;
    _follow.backgroundColor = [AppColorProvider foregroundColor2];
    _follow.tintColor = [AppColorProvider textColor];
    [_follow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_follow addTarget:self action:@selector(followPressed) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *info = [[UIStackView alloc] initWithArrangedSubviews:@[_author,_dateLabel]];
    info.axis = UILayoutConstraintAxisVertical;
    info.spacing = 3;
    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[_avatar,info,_follow]];
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 12;
    _summary = [UILabel new];
    _summary.numberOfLines = 5;
    _summary.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _summary.adjustsFontForContentSizeCategory = YES;
    _cover = FeedImage(UIViewContentModeScaleAspectFill);
    _comments = [UIButton buttonWithType:UIButtonTypeSystem];
    [_comments setImage:[UIImage systemImageNamed:@"bubble.left"] forState:UIControlStateNormal];
    [_comments setTitle:@"  Комментарии" forState:UIControlStateNormal];
    _comments.tintColor = [AppColorProvider primaryColor];
    _comments.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [_comments addTarget:self action:@selector(commentsPressed) forControlEvents:UIControlEventTouchUpInside];
    _stats = [UILabel new];
    _stats.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightMedium];
    _stats.textColor = [AppColorProvider textSecondaryColor];
    _stats.textAlignment = NSTextAlignmentRight;
    _stats.adjustsFontSizeToFitWidth = YES;
    _stats.minimumScaleFactor = .75;
    UIStackView *footer = [[UIStackView alloc] initWithArrangedSubviews:@[_comments,_stats]];
    footer.spacing = 12;
    [footer.heightAnchor constraintEqualToConstant:44].active = YES;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[header, _summary, _cover,footer]];
    [stack setCustomSpacing:2 afterView:_cover];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    UILayoutGuide *guide = card.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:guide.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor]
    ]];
    return self;
}
@end

@interface FeedViewController ()
@property(nonatomic, strong) NSMutableArray<FeedPost*> *posts;
@property(nonatomic, strong) UIButton *more;
@property(nonatomic) BOOL loading;
@property(nonatomic, strong) UISegmentedControl *mode;
@property(nonatomic, strong) NSMutableSet<NSNumber*> *changing;
@property(nonatomic) int32_t page;
@end

@implementation FeedViewController
-(void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"anixart.feed", @"");
    self.tableView.backgroundColor = [AppColorProvider foregroundColor1];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 285;
    self.posts = [NSMutableArray array];
    self.changing = [NSMutableSet set];
    self.mode = [[UISegmentedControl alloc] initWithItems:@[@"Моя лента",@"Свежее"]];
    self.mode.selectedSegmentTintColor = [AppColorProvider selectionSurface];
    self.mode.selectedSegmentIndex = 1;
    [self.mode addTarget:self action:@selector(changeMode) forControlEvents:UIControlEventValueChanged];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,60)];
    self.mode.frame = CGRectMake(16, 8, MIN(285,header.bounds.size.width-32),40);
    [header addSubview:self.mode];
    self.tableView.tableHeaderView = header;
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(refreshFeed) forControlEvents:UIControlEventValueChanged];
    self.more = [UIButton buttonWithType:UIButtonTypeSystem];
    self.more.frame = CGRectMake(0, 0, self.view.bounds.size.width, 56);
    [self.more addTarget:self action:@selector(loadMore) forControlEvents:UIControlEventTouchUpInside];
    [self refreshFeed];
}
-(void)changeMode {
    [self.posts removeAllObjects];
    [self.tableView reloadData];
    [self.tableView setContentOffset:CGPointMake(0,-self.tableView.adjustedContentInset.top) animated:NO];
    [self refreshFeed];
}
-(void)refreshFeed { [self loadPage:0]; }
-(void)loadMore { [self loadPage:self.page]; }
-(void)loadPage:(int32_t)page {
    if (self.loading) return;
    self.loading = YES;
    self.mode.enabled = NO;
    BOOL personalized = self.mode.selectedSegmentIndex == 0;
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    spinner.frame = self.more.frame;
    [spinner startAnimating];
    self.tableView.tableFooterView = spinner;
    NSMutableArray *batch = [NSMutableArray array];
    __block BOOL end = NO;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        anixart::Pageable<anixart::Article>::UPtr pages;
        if (personalized) {
            anixart::requests::ArticlesFilterRequest request{};
            request.channel_id = anixart::ChannelID(0);
            request.date_filter = anixart::requests::ArticlesFilterRequest::DateFilter::None;
            pages = api->articles().get_articles(request, page);
        } else {
            pages = api->articles().get_latest_articles(page);
        }
        if (!pages) return YES;
        auto articles = pages->get();
        for (const auto& article : articles) {
            FeedPost *post = ReadPost(article);
            if (post) [batch addObject:post];
        }
        end = articles.empty() || pages->is_end();
        return NO;
    } completion:^(BOOL failed) {
        self.loading = NO;
        self.mode.enabled = YES;
        [self.refreshControl endRefreshing];
        self.page = failed ? page : page + 1;
        if (!failed) {
            if (!page) [self.posts removeAllObjects];
            [self.posts addObjectsFromArray:batch];
        }
        [self.more setTitle:failed ? NSLocalizedString(@"anixart.retry", @"") : NSLocalizedString(@"anixart.more", @"") forState:UIControlStateNormal];
        self.tableView.tableFooterView = failed || !end ? self.more : nil;
        UILabel *status = [UILabel new];
        status.textAlignment = NSTextAlignmentCenter;
        status.textColor = [AppColorProvider textSecondaryColor];
        status.text = failed ? NSLocalizedString(@"anixart.error", @"") : NSLocalizedString(@"anixart.empty", @"");
        self.tableView.backgroundView = self.posts.count ? nil : status;
        [self.tableView reloadData];
    }];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return self.posts.count; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)index {
    FeedCell *cell = [table dequeueReusableCellWithIdentifier:@"post"];
    if (!cell) cell = [[FeedCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"post"];
    FeedPost *post = self.posts[index.row];
    cell.author.text = post.author;
    cell.dateLabel.text = [NSDateFormatter localizedStringFromDate:post.date dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];
    [cell.avatar tryLoadImageWithURL:post.avatar];
    cell.follow.hidden = post.channelID <= 0;
    cell.follow.enabled = ![self.changing containsObject:@(post.channelID)];
    [cell.follow setTitle:post.subscribed ? @"Подписан" : @"Подписаться" forState:UIControlStateNormal];
    __weak FeedViewController *weakSelf = self;
    cell.onFollow = ^{ [weakSelf confirmFollow:post]; };
    cell.stats.text = [NSString stringWithFormat:@"↪  %ld     ★  %ld",(long)post.reposts,(long)post.score];
    cell.stats.accessibilityLabel = [NSString stringWithFormat:@"Репосты %ld, оценка %ld",(long)post.reposts,(long)post.score];
    cell.openComments = ^{
        AXDiscussion *thread = [[AXDiscussion alloc] initWithStyle:UITableViewStyleInsetGrouped];
        thread.articleID = post.articleID;
        [weakSelf.navigationController pushViewController:thread animated:YES];
    };
    cell.summary.text = post.body;
    cell.summary.hidden = !post.body.length;
    cell.cover.hidden = !post.media.count;
    [cell.cover tryLoadImageWithURL:post.media.firstObject];
    return cell;
}
-(void)confirmFollow:(FeedPost*)post {
    if (post.channelID <= 0 || [self.changing containsObject:@(post.channelID)]) return;
    BOOL enable = !post.subscribed;
    NSString *title = enable ? @"Подписаться" : @"Отписаться";
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:post.author message:nil preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [sheet addAction:[UIAlertAction actionWithTitle:title style:enable ? UIAlertActionStyleDefault : UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        int64_t channel = post.channelID;
        [self.changing addObject:@(channel)];
        [self.tableView reloadData];
        [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
            if (enable) api->articles().subscribe_to_channel(anixart::ChannelID(channel));
            else api->articles().unsubscribe_to_channel(anixart::ChannelID(channel));
            return NO;
        } completion:^(BOOL failed) {
            [self.changing removeObject:@(channel)];
            if (!failed) {
                for (FeedPost *item in self.posts) if (item.channelID == channel) item.subscribed = enable;
            } else if (self.view.window && !self.presentedViewController) {
                UIAlertController *error = [UIAlertController alertControllerWithTitle:@"Не удалось изменить подписку" message:nil preferredStyle:UIAlertControllerStyleAlert];
                [error addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
                [self presentViewController:error animated:YES completion:nil];
            }
            [self.tableView reloadData];
        }];
    }]];
    [self presentViewController:sheet animated:YES completion:nil];
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)index {
    [table deselectRowAtIndexPath:index animated:YES];
    FeedPost *post = self.posts[index.row];
    UIViewController *reader = [UIViewController new];
    reader.title = post.author;
    UITextView *text = [UITextView new];
    text.editable = NO;
    text.dataDetectorTypes = UIDataDetectorTypeLink;
    text.backgroundColor = [AppColorProvider backgroundColor];
    text.scrollEnabled = NO;
    text.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    text.adjustsFontForContentSizeCategory = YES;
    text.text = post.body;
    text.hidden = !post.body.length;
    UIScrollView *scroll = [UIScrollView new];
    scroll.backgroundColor = [AppColorProvider backgroundColor];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[text]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-16],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32]
    ]];
    for (NSURL *url in post.media) {
        LoadableImageView *image = FeedImage(UIViewContentModeScaleAspectFit);
        [stack addArrangedSubview:image];
        [image tryLoadImageWithURL:url];
    }
    __weak UIViewController *weakReader = reader;
    int64_t articleID = post.articleID;
    UIAction *open = [UIAction actionWithTitle:@"Комментарии" image:[UIImage systemImageNamed:@"bubble.left.and.bubble.right"] identifier:nil handler:^(__kindof UIAction *action) {
        AXDiscussion *comments = [[AXDiscussion alloc] initWithStyle:UITableViewStyleInsetGrouped];
        comments.articleID = articleID;
        [weakReader.navigationController pushViewController:comments animated:YES];
    }];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem primaryAction:open];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:48].active = YES;
    [stack addArrangedSubview:button];
    reader.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:open];
    reader.view = scroll;
    [self.navigationController pushViewController:reader animated:YES];
}
@end