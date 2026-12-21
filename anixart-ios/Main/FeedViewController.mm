#import "FeedViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "LoadableView.h"

@interface FeedPost : NSObject
@property(nonatomic, copy) NSString *author;
@property(nonatomic, copy) NSString *body;
@property(nonatomic, copy) NSArray<NSURL*> *media;
@end
@implementation FeedPost
@end

static NSString *FeedString(const std::string& value) {
    return [NSString stringWithUTF8String:value.c_str()] ?: @"";
}

static FeedPost *ReadPost(const anixart::Article::Ptr& article) {
    using namespace anixart;
    if (!article || article->is_deleted) return nil;
    FeedPost *post = [FeedPost new];
    post.author = article->channel ? FeedString(article->channel->title) :
                  article->author ? FeedString(article->author->username) : @"Anixart";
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
@property(nonatomic, strong) UILabel *summary;
@property(nonatomic, strong) LoadableImageView *cover;
@end
@implementation FeedCell
-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString*)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (!self) return nil;
    self.backgroundColor = [AppColorProvider foregroundColor1];
    _author = [UILabel new];
    _author.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    _author.textColor = [AppColorProvider primaryColor];
    _summary = [UILabel new];
    _summary.numberOfLines = 5;
    _summary.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _summary.adjustsFontForContentSizeCategory = YES;
    _cover = FeedImage(UIViewContentModeScaleAspectFill);
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_author, _summary, _cover]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:stack];
    UILayoutGuide *guide = self.contentView.layoutMarginsGuide;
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
@property(nonatomic) int32_t page;
@end

@implementation FeedViewController
-(void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"anixart.feed", @"");
    self.tableView.backgroundColor = [AppColorProvider backgroundColor];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 150;
    self.posts = [NSMutableArray array];
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(refreshFeed) forControlEvents:UIControlEventValueChanged];
    self.more = [UIButton buttonWithType:UIButtonTypeSystem];
    self.more.frame = CGRectMake(0, 0, self.view.bounds.size.width, 56);
    [self.more addTarget:self action:@selector(loadMore) forControlEvents:UIControlEventTouchUpInside];
    [self refreshFeed];
}
-(void)refreshFeed { [self loadPage:0]; }
-(void)loadMore { [self loadPage:self.page]; }
-(void)loadPage:(int32_t)page {
    if (self.loading) return;
    self.loading = YES;
    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    spinner.frame = self.more.frame;
    [spinner startAnimating];
    self.tableView.tableFooterView = spinner;
    NSMutableArray *batch = [NSMutableArray array];
    __block BOOL end = NO;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        auto pages = api->articles().get_latest_articles(page);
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
    cell.summary.text = post.body;
    cell.summary.hidden = !post.body.length;
    cell.cover.hidden = !post.media.count;
    [cell.cover tryLoadImageWithURL:post.media.firstObject];
    return cell;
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
    reader.view = scroll;
    [self.navigationController pushViewController:reader animated:YES];
}
@end