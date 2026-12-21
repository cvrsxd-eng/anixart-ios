//
//  MainViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 28.08.2024.
//

#import <Foundation/Foundation.h>
#import "MainViewController.h"
#import "AppColor.h"
#import "LibanixartApi.h"
#import "ReleaseViewController.h"
#import "StringCvt.h"
#import "ReleasesTableViewController.h"
#import "ReleasesViewController.h"
#import "FilterViewController.h"

anixart::FilterPages::UPtr construct_filter_request_pages(anixart::Api* api, const std::optional<anixart::Release::Status> status, const std::optional<anixart::Release::Category> category) {
    anixart::requests::FilterRequest filter_request;
    filter_request.status = status;
    filter_request.category = category;
    return api->search().filter_search(filter_request, false, 0);
}

static anixart::FilterPages::UPtr countryPages(anixart::Api *api, NSString *country) {
    anixart::requests::FilterRequest request;
    request.country = TO_STDSTRING(country);
    return api->search().filter_search(request, false, 0);
}

@interface MainViewController () <UISearchBarDelegate>
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) ReleasesViewController *personal;
@property(nonatomic, retain) SegmentedPageViewController* page_view_controler;

@end

@implementation MainViewController

-(void)viewDidLoad {
    [super viewDidLoad];
    
    _api_proxy = [LibanixartApi sharedInstance];
    
    [self setup];
    [self setupLayout];
}

-(anixart::FilterPages::UPtr)personalPages {
    anixart::requests::FilterRequest request;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *country = [defaults stringForKey:@"home.country"];
    if (country.length) request.country = TO_STDSTRING(country);
    NSInteger status = [defaults integerForKey:@"home.status"];
    if (status >= 1 && status <= 3) request.status = static_cast<anixart::Release::Status>(status);
    return _api_proxy.api->search().filter_search(request, false, 0);
}
-(void)configurePersonal {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Моя вкладка" message:@"Выбери страну или статус. Фильтры можно сочетать." preferredStyle:UIAlertControllerStyleActionSheet];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray *options = @[@"Все страны",@"Япония",@"Китай",@"Все статусы",@"Завершенные",@"Онгоинги",@"Анонсы"];
    for (NSInteger i = 0; i < options.count; i++) {
        NSString *country = [defaults stringForKey:@"home.country"] ?: @"";
        BOOL active = i < 3 ? [country isEqualToString:(i ? options[i] : @"")] : [defaults integerForKey:@"home.status"] == i-3;
        NSString *title = active ? [@"✓  " stringByAppendingString:options[i]] : options[i];
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            if (i < 3) [defaults setObject:(i ? options[i] : @"") forKey:@"home.country"];
            else [defaults setInteger:i-3 forKey:@"home.status"];
            [self.personal setPages:[self personalPages]];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Расширенный поиск" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self.navigationController pushViewController:[FilterViewController new] animated:YES];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = _page_view_controler.leadingButton;
    sheet.popoverPresentationController.sourceRect = _page_view_controler.leadingButton.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}
-(void)setup {
    _page_view_controler = [SegmentedPageViewController new];
    UIButton *filter = [UIButton buttonWithType:UIButtonTypeSystem];
    [filter setImage:[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
    filter.accessibilityLabel = @"Настроить мою вкладку";
    [filter addTarget:self action:@selector(configurePersonal) forControlEvents:UIControlEventTouchUpInside];
    _page_view_controler.leadingButton = filter;
    ReleasesPageableDataProvider *personalData = [[ReleasesPageableDataProvider alloc] initWithPages:[self personalPages]];
    personalData.emptyHint = @"К сожалению, не удалось ничего найти по указанным вами фильтрам";
    __weak MainViewController *weakHome = self;
    personalData.configureEmptyList = ^{ [weakHome configurePersonal]; };
    _personal = [[ReleasesViewController alloc] initWithReleasesPageableDataProvider:personalData];
    [_page_view_controler setPageViewControllers:@[
       _personal,
       [[ReleasesViewController alloc] initWithPages:countryPages(_api_proxy.api, @"Япония")],
       [[ReleasesViewController alloc] initWithPages:countryPages(_api_proxy.api, @"Китай")],
       [[ReleasesViewController alloc] initWithPages:construct_filter_request_pages(_api_proxy.api, std::nullopt, std::nullopt)],
       [[ReleasesViewController alloc] initWithPages:construct_filter_request_pages(_api_proxy.api, anixart::Release::Status::Ongoing, std::nullopt)],
       [[ReleasesViewController alloc] initWithPages:construct_filter_request_pages(_api_proxy.api, anixart::Release::Status::Upcoming, std::nullopt)],
       [[ReleasesViewController alloc] initWithPages:construct_filter_request_pages(_api_proxy.api, anixart::Release::Status::Finished, std::nullopt)],
       [[ReleasesViewController alloc] initWithPages:construct_filter_request_pages(_api_proxy.api, std::nullopt, anixart::Release::Category::Movies)],
       [[ReleasesViewController alloc] initWithPages:construct_filter_request_pages(_api_proxy.api, std::nullopt, anixart::Release::Category::Ova)]
   ]];
    [_page_view_controler setSegmentTitles:@[
        @"Моя вкладка", @"Аниме", @"Дунхуа", @"Последнее",
        NSLocalizedString(@"app.pages.releases.ongoing", ""),
        NSLocalizedString(@"app.pages.releases.upcoming", ""),
        NSLocalizedString(@"app.pages.releases.finished", ""),
        NSLocalizedString(@"app.pages.releases.movies", ""),
        NSLocalizedString(@"app.pages.releases.ova", "")
    ]];
    
    [self addChildViewController:_page_view_controler];
    
    [self.view addSubview:_page_view_controler.view];
    
    _page_view_controler.view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_page_view_controler.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_page_view_controler.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_page_view_controler.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_page_view_controler.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    [_page_view_controler didMoveToParentViewController:self];
}

-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}

@end
