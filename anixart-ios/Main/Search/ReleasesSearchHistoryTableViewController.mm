//
//  HistoryTableViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 12.03.2025.
//

#import <Foundation/Foundation.h>
#import "ReleasesSearchHistoryTableViewController.h"
#import "AppColor.h"
#import "AppDataController.h"

@interface ReleasesSearchHistoryTableViewCell : UITableViewCell
@property(nonatomic, retain) UIImageView* magnifier_image_view;
@property(nonatomic, retain) UILabel* history_item_label;

+(NSString*)getIdentifier;
-(void)setHistoryText:(NSString*)text;
-(NSString*)getHistoryText;
@end

@interface ReleasesSearchHistoryTableViewController ()
@property(nonatomic) AppDataController* app_data_controller;
@property(nonatomic, retain) UITableView* table_view;
@property(nonatomic,copy) NSArray<NSString*> *matches;
@property(nonatomic,copy) NSString *query;
@end

@implementation ReleasesSearchHistoryTableViewCell

+(NSString*)getIdentifier {
    return @"ReleasesSearchHistoryTableViewCell";
}

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    _magnifier_image_view = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"clock.arrow.circlepath"]];
    _magnifier_image_view.contentMode = UIViewContentModeScaleAspectFit;
    _history_item_label = [UILabel new];
    _history_item_label.font = [UIFont systemFontOfSize:16];
    [self.contentView addSubview:_magnifier_image_view];
    [self.contentView addSubview:_history_item_label];
    _magnifier_image_view.translatesAutoresizingMaskIntoConstraints = NO;
    _history_item_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_magnifier_image_view.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:18],
        [_magnifier_image_view.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_magnifier_image_view.widthAnchor constraintEqualToConstant:20],
        [_magnifier_image_view.heightAnchor constraintEqualToConstant:20],
        [_history_item_label.leadingAnchor constraintEqualToAnchor:_magnifier_image_view.trailingAnchor constant:16],
        [_history_item_label.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
        [_history_item_label.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor]
    ]];
}
-(void)setupLayout {
    self.backgroundColor = [AppColorProvider backgroundColor];
    _magnifier_image_view.tintColor = [AppColorProvider textSecondaryColor];
    _history_item_label.textColor = [AppColorProvider textColor];
}

-(void)setHistoryText:(NSString*)text {
    _history_item_label.text = text;
}
-(NSString*)getHistoryText {
    return _history_item_label.text;
}

@end


@implementation ReleasesSearchHistoryTableViewController

-(void)viewDidLoad {
    [super viewDidLoad];
    
    _app_data_controller = [AppDataController sharedInstance];
    
    [self setup];
    [self setupLayout];
}

-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self filterHistory:_query ?: @""];
}

-(void)setup {
    _table_view = [UITableView new];
    _table_view.delegate = self;
    _table_view.dataSource = self;
    _table_view.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table_view.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    if (@available(iOS 15.0, *)) _table_view.sectionHeaderTopPadding = 0;
    [_table_view registerClass:ReleasesSearchHistoryTableViewCell.class forCellReuseIdentifier:[ReleasesSearchHistoryTableViewCell getIdentifier]];
    
    [self.view addSubview:_table_view];
    
    _table_view.translatesAutoresizingMaskIntoConstraints = NO;

    [NSLayoutConstraint activateConstraints:@[
        [_table_view.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_table_view.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [_table_view.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor]
    ]];
    if (@available(iOS 15.0, *)) {
        [_table_view.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor].active = YES;
    } else {
        [_table_view.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor].active = YES;
    }
}

-(void)setupLayout {
    _table_view.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)filterHistory:(NSString*)query {
    _query = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    NSMutableArray *items = [NSMutableArray array];
    for (NSString *item in [_app_data_controller getSearchHistory]) {
        if (!_query.length || ([item localizedCaseInsensitiveContainsString:_query] && [item caseInsensitiveCompare:_query] != NSOrderedSame))
            [items addObject:item];
    }
    _matches = items;
    [_table_view reloadData];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section {
    return _matches.count + (_query.length ? 1 : 0);
}
-(CGFloat)tableView:(UITableView*)table heightForHeaderInSection:(NSInteger)section {
    return _query.length || _matches.count ? 54 : 124;
}
-(UIView*)tableView:(UITableView*)table viewForHeaderInSection:(NSInteger)section {
    UIView *header = [UIView new];
    header.backgroundColor = [AppColorProvider backgroundColor];
    UILabel *label = [UILabel new];
    label.textColor = [AppColorProvider textColor];
    label.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
    label.text = _query.length ? @"Поиск" : @"История поиска";
    label.frame = CGRectMake(16,12,MAX(1,table.bounds.size.width-126),30);
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [header addSubview:label];
    if (!_query.length && _matches.count) {
        UIButton *clear = [UIButton buttonWithType:UIButtonTypeSystem];
        [clear setTitle:@"Очистить" forState:UIControlStateNormal];
        clear.tintColor = [AppColorProvider primaryColor];
        clear.frame = CGRectMake(table.bounds.size.width-108,5,100,44);
        clear.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [clear addTarget:self action:@selector(confirmClear) forControlEvents:UIControlEventTouchUpInside];
        [header addSubview:clear];
    } else if (!_query.length) {
        label.text = @"Что посмотреть?";
        label.frame = CGRectMake(16,24,table.bounds.size.width-32,30);
        UILabel *hint = [UILabel new];
        hint.text = @"Введите название аниме. Здесь появятся ваши недавние запросы.";
        hint.numberOfLines = 0;
        hint.font = [UIFont systemFontOfSize:15];
        hint.textColor = [AppColorProvider textSecondaryColor];
        hint.frame = CGRectMake(16,56,table.bounds.size.width-32,62);
        hint.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [header addSubview:hint];
    }
    return header;
}
-(void)confirmClear {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Очистить историю поиска?" message:@"Все сохранённые запросы на этом устройстве будут удалены." preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Очистить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self->_app_data_controller clearSearchHistory];
        [self filterHistory:@""];
    }]];
    [self presentViewController:sheet animated:YES completion:nil];
}
-(CGFloat)tableView:(UITableView*)table heightForRowAtIndexPath:(NSIndexPath*)path { return 52; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)path {
    ReleasesSearchHistoryTableViewCell *cell = [table dequeueReusableCellWithIdentifier:[ReleasesSearchHistoryTableViewCell getIdentifier] forIndexPath:path];
    BOOL submit = _query.length && path.row == 0;
    [cell setHistoryText:submit ? _query : _matches[path.row-(_query.length ? 1 : 0)]];
    cell.magnifier_image_view.image = [UIImage systemImageNamed:submit ? @"magnifyingglass" : @"clock.arrow.circlepath"];
    cell.magnifier_image_view.tintColor = submit ? [AppColorProvider primaryColor] : [AppColorProvider textSecondaryColor];
    cell.history_item_label.textColor = submit ? [AppColorProvider primaryColor] : [AppColorProvider textColor];
    if (submit) {
        cell.accessoryView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.right"]];
    } else {
        UIButton *remove = [UIButton buttonWithType:UIButtonTypeSystem];
        [remove setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
        remove.accessibilityLabel = @"Удалить запрос";
        remove.frame = CGRectMake(0,0,44,44);
        [remove addTarget:self action:@selector(removeQuery:) forControlEvents:UIControlEventTouchUpInside];
        cell.accessoryView = remove;
    }
    cell.accessoryView.tintColor = [AppColorProvider textSecondaryColor];
    return cell;
}
-(void)removeQuery:(UIButton*)button {
    NSIndexPath *path = [_table_view indexPathForRowAtPoint:[button convertPoint:CGPointMake(10,10) toView:_table_view]];
    if (path) [self removeRow:path];
}
-(void)removeRow:(NSIndexPath*)path {
    NSInteger index = path.row-(_query.length ? 1 : 0);
    if (index < 0 || index >= (NSInteger)_matches.count) return;
    NSUInteger original = [[_app_data_controller getSearchHistory] indexOfObject:_matches[index]];
    if (original != NSNotFound) [_app_data_controller removeSearchHistoryItemAtIndex:original];
    [self filterHistory:_query];
}
-(UISwipeActionsConfiguration*)tableView:(UITableView*)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath*)path {
    if (_query.length && !path.row) return nil;
    UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Удалить" handler:^(UIContextualAction *action, UIView *view, void (^done)(BOOL)) {
        [self removeRow:path];
        done(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[remove]];
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)path {
    [table deselectRowAtIndexPath:path animated:YES];
    NSString *text = _query.length && !path.row ? _query : _matches[path.row-(_query.length ? 1 : 0)];
    [_app_data_controller addSearchHistoryItem:text];
    [_delegate releasesSearchHistoryTableViewController:self didSelectHistoryItem:text];
    [self filterHistory:@""];
}
@end
