#import "SourceSelectViewController.h"
#import "PlayerViewController.h"
#import "EpisodeSelectViewController.h"

@implementation SourceSelectViewController {
    anixart::ReleaseID _rid;
    anixart::EpisodeTypeID _tid;
}
-(instancetype)initWithReleaseID:(anixart::ReleaseID)rid typeID:(anixart::EpisodeTypeID)tid typeName:(NSString*)name {
    self = [super initWithStyle:UITableViewStylePlain];
    if (!self) return nil;
    _rid = rid;
    _tid = tid;
    self.heading = name;
    return self;
}
-(void)viewDidLoad {
    self.context = self.releaseTitle;
    __weak SourceSelectViewController *owner = self;
    self.pick = ^(NSDictionary *entry) {
        SourceSelectViewController *vc = owner;
        if (!vc) return;
        EpisodeSelectViewController *next = [[EpisodeSelectViewController alloc] initWithReleaseID:vc->_rid typeID:vc->_tid typeName:vc.heading sourceID:anixart::EpisodeSourceID([entry[@"id"] longLongValue]) sourceName:entry[@"name"]];
        next.releaseTitle = vc.releaseTitle;
        [vc.navigationController pushViewController:next animated:YES];
    };
    [super viewDidLoad];
}
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    NSDictionary *session = [PlayerViewController lastSession:_rid];
    self.selectedID = [session[@"type"] isEqual:@(static_cast<int64_t>(_tid))] ? session[@"source"] : nil;
    [self.tableView reloadData];
}
-(NSArray*)entriesFromAPI:(anixart::Api*)api {
    NSMutableArray *rows = [NSMutableArray array];
    for (auto item : api->episodes().get_release_sources(_rid,_tid))
        if (item) [rows addObject:AXSourceEntry(item)];
    return rows;
}
@end
