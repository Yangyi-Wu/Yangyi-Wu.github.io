require "nokogiri"
require "yaml"
require "date"
require "pathname"
require "open3"
require "set"
require "json"
require "uri"

root = Pathname.new(ARGV.fetch(0, "_site"))
node = ENV.fetch("NODE_EXE", "node")
records = YAML.safe_load_file("_data/publication_records.yml")
publication_images = JSON.parse(File.read("_data/publication_images.json", encoding: "UTF-8"))
refined_figures = {
  "2019-01-01-private-rental-housing-market-shanghai-open-data" => "/images/publications/rental-employment-access-2019-v2-reviewed.png",
  "2019-02-01-housing-prices-shanghai-open-data" => "/images/publications/housing-urban-context-2019-v2-reviewed.png",
  "2019-03-01-urban-amenity-human-capital-employment-distribution-shanghai" => "/images/publications/amenity-employment-sectors-2019-v2-reviewed.png",
  "2019-04-01-innovation-network-capabilities-sustainable-development-regional-economies" => "/images/publications/network-access-control-2019-v2-reviewed.png",
  "2020-02-01-spatial-heterogeneity-housing-prices-large-datasets" => "/images/publications/housing-connectivity-2020-v2-reviewed.png",
  "2020-03-01-firm-suburbanization-urban-sprawl" => "/images/publications/firm-sector-neighborhood-2020-v2-reviewed.png",
  "2020-04-01-regional-inequality-spatial-polarization-place-mobility-jiangsu" => "/images/publications/regional-gap-structure-2020-v2-reviewed.png",
  "2021-01-01-trip-generation-trip-chains-polycentric-development-utah" => "/images/publications/polycentricity-trip-chains-2021-v2-reviewed.png",
  "2022-01-01-amenity-firm-agglomeration-local-creativity-producer-services-shanghai" => "/images/publications/amenity-creativity-spatial-context-2022-v2-reviewed.png",
  "2022-02-01-neighborhood-built-environment-resilience-transportation-covid" => "/images/publications/transit-loss-recovery-2022-v2-reviewed.png",
  "2023-03-01-urban-form-spatiotemporal-vulnerability-covid" => "/images/publications/urban-form-stage-context-2023-v2-reviewed.png",
  "2023-04-01-remote-sensing-watershed-new-paradigm" => "/images/publications/watershed-integrated-agenda-2023-v2-reviewed.png",
  "2023-05-01-regional-development-inequality-city-regions-yangtze-river-delta" => "/images/publications/city-region-provincial-scales-2023-v2-reviewed.png",
  "2023-06-01-sprawl-development-urban-amenity-china" => "/images/publications/sprawl-amenity-legacy-2023-v2-reviewed.png",
  "2023-07-01-tech-firm-births-agglomeration-economies" => "/images/publications/agglomeration-scales-reviewed.png",
  "2023-09-01-green-infrastructure-inequality-covid" => "/images/publications/green-alternatives-joint-response-2023-v2-reviewed.png",
  "2023-10-01-regional-drinking-water-pakistan" => "/images/publications/water-inequality-spatial-concentration-2023-v2-reviewed.png",
  "2023-11-01-urban-form-air-pollution-walking" => "/images/publications/walking-frequency-duration-2023-v2-reviewed.png",
  "2023-12-01-vulnerable-populations-affordable-housing" => "/images/publications/housing-needs-policy-access-2023-v2-reviewed.png",
  "2024-01-01-urban-structure-housing-prices-amenity-nanjing" => "/images/publications/amenity-double-role-regimes-2024-v2-reviewed.png",
  "2024-02-01-producer-services-shanghai" => "/images/publications/producer-services-sector-context-2024-v2-reviewed.png",
  "2025-05-01-urban-park-equity-wuhan" => "/images/publications/park-supply-demand-matching-2025-v2-reviewed.png",
  "2025-06-01-park-use-covid-peri-urban" => "/images/publications/park-equity-experience-v5-reviewed.png",
  "2025-07-01-multi-scale-geographic-environmental-monitoring" => "/images/publications/monitoring-cross-scale-agenda-2025-v2-reviewed.png",
  "2025-08-01-urban-expansion-vegetation-growth" => "/images/publications/vegetation-dynamic-context-2025-v2-reviewed.png",
  "2025-09-01-neighborhood-amenity-housing-prices-urban-china" => "/images/publications/amenity-housing-framework-v2-reviewed.png",
  "2025-10-01-urban-amenities-knowledge-intensive-industry-locations" => "/images/publications/amenity-industry-nested-v2-reviewed.png",
  "2025-11-01-institutions-urban-space-residential-markets-shanghai" => "/images/publications/housing-tenure-institutional-reviewed.png",
  "2025-12-01-polycentric-urban-development-china" => "/images/publications/polycentric-cartographic-reviewed.png",
  "2026-01-01-urban-sprawl" => "/images/publications/sprawl-definition-patterns-2026-v2-reviewed.png",
  "2026-12-01-urban-form-politico-economic-transition-greater-bay-area" => "/images/publications/urban-form-power-capital-2026-v3-reviewed.png"
}
themes = YAML.safe_load_file("_data/publication_themes.yml")
scholar = YAML.safe_load_file("_data/scholar.yml")
publication_categories = YAML.safe_load_file("_config.yml", aliases: true).fetch("publication_category")
publications = {}
checked_scripts = Set.new

def check(condition, message)
  raise message unless condition
end

def html(root, path)
  candidates = [root.join(path.delete_prefix("/")), root.join(path.delete_prefix("/") + ".html"), root.join(path.delete_prefix("/"), "index.html")]
  file = candidates.find(&:file?)
  raise "Missing page: #{path}" unless file
  Nokogiri::HTML(File.read(file, encoding: "UTF-8"))
end

def check_navigation(page, path)
  chinese = path.start_with?("/zh/")
  prefix = chinese ? "/zh" : ""
  slugs = %w[about research people publications join]
  links = page.css("#site-nav .masthead__menu-item:not(.persist) a")
  check(links.map { |a| a["href"] } == slugs.map { |slug| "#{prefix}/#{slug}/" }, "Expected five primary sections: #{path}")
  titles = chinese ? %w[课题组 研究方向 团队成员 论文成果 学术交流与招生] : ["About", "Research", "People", "Publications", "Join Us"]
  check(links.map(&:text) == titles, "Incorrect localized navigation labels: #{path}")
  brand = page.at_css("#site-nav .masthead__menu-item--lg a")
  check(brand["href"] == (chinese ? "/zh/" : "/en/"), "Brand must return to the localized homepage: #{path}")
  check(page.at_css(".footer-archive a")["href"] == "#{prefix}/news/", "Missing news archive access: #{path}")
  local_path = path.delete_prefix(prefix)
  parent = {"/projects/" => "/research/", "/cv/" => "/people/"}[local_path]
  parent = "/publications/" if local_path.start_with?("/publication/")
  active = page.css("#site-nav a[aria-current]")
  if parent
    check(active.length == 1 && active.first["href"] == "#{prefix}#{parent}" && active.first["aria-current"] == "location", "Incorrect parent navigation: #{path}")
  elsif slugs.any? { |slug| local_path == "/#{slug}/" }
    check(active.length == 1 && active.first["href"] == path && active.first["aria-current"] == "page", "Incorrect current page: #{path}")
  else
    check(active.empty?, "Unrelated section highlighted: #{path}")
  end
end

scholar_records = scholar.fetch("publications")
check(records.fetch("2020-01-01-spatial-analysis-uneven-metropolitan-development-big-data").fetch("visual_reviewed") == false, "The doctoral dissertation must remain text-only")
check(themes.keys.sort == records.keys.sort, "Incomplete publication theme assignments")
check(themes.values.all? { |ids| !ids.empty? && (ids - %w[transformation restructuring inequality methods]).empty? }, "Invalid research theme")
check(scholar_records.keys.sort == records.keys.sort, "Scholar and publication records differ")
check(scholar_records.length == scholar.fetch("publication_count"), "Incomplete Scholar snapshot")
check(scholar_records.values.map { |record| record.fetch("id") }.uniq.length == scholar_records.length, "Duplicate Scholar article IDs")

Dir.glob("_publications/*.md").each do |source|
  data = YAML.safe_load(File.read(source, encoding: "UTF-8").split(/^---\s*$\n?/)[1], permitted_classes: [Date, Time])
  record = records.fetch(File.basename(source, ".md"))
  scholar_record = scholar_records.fetch(File.basename(source, ".md"))
  check(data.fetch("date").year == scholar_record.fetch("year"), "Scholar year mismatch: #{source}")
  english_path = data.fetch("permalink")
  publications[english_path] = data.merge(record)
  ["en", "zh"].each do |language|
    path = language == "zh" ? "/zh#{english_path}" : english_path
    page = html(root, path)
    check_navigation(page, path)
    check(page.at_css("html")["lang"] == language, "Wrong language: #{path}")
    check(page.at_css(".publication-authors").text == record.fetch("authors"), "Missing authors: #{path}")
    check(page.css(".publication-authors strong").map(&:text) == ["Wu, Y."], "PI author emphasis missing or incorrect: #{path}")
    scholar_url = "https://scholar.google.com/citations?view_op=view_citation&user=#{scholar.fetch('profile_id')}&citation_for_view=#{scholar.fetch('profile_id')}:#{scholar_record.fetch('id')}"
    check(page.css(".publication-links a").any? { |link| link["href"] == scholar_url }, "Wrong Scholar record link: #{path}")
    alternate = page.at_css("[data-language-option]")
    target = language == "zh" ? english_path : "/zh#{english_path}"
    check(alternate && alternate["href"] == target, "Wrong language counterpart: #{path}")
    nav_paths = page.css("#site-nav a[href]").reject { |a| a["data-language-option"] }.map { |a| a["href"] }
    check(nav_paths.all? { |p| language == "zh" ? p.start_with?("/zh/") : !p.start_with?("/zh/") }, "Mixed navigation: #{path}")
    check(page.css("[data-publication-lang]").empty?, "Language still depends on hiding text: #{path}")
    if record["doi"]
      check(page.css(".publication-links a").any? { |a| a["href"] == "https://doi.org/#{record['doi']}" }, "Missing DOI: #{path}")
    end
    check(page.css(".publication-figure").length == (record["visual_reviewed"] ? 1 : 0), "Unreviewed illustration: #{path}")
    headings = page.css(".page__content h2").map(&:text)
    check(headings.length == (record["summary_reviewed"] ? 2 : 0), "Unreviewed summary: #{path}")
    if refined_figures.key?(File.basename(source, ".md"))
      visual = refined_figures.fetch(File.basename(source, ".md"))
      check(record.fetch("visual") == visual && record.fetch("thumbnail") == visual, "Stale refined-figure reference: #{path}")
      image_info = publication_images.fetch(visual)
      figure = page.at_css(".publication-figure")
      image = figure.at_css("img")
      check(figure.at_css("figcaption").text == record.fetch("visual_caption_#{language}"), "Missing reviewed bilingual figure caption: #{path}")
      check(image["alt"] == record.fetch("visual_alt_#{language}"), "Missing localized figure description: #{path}")
      check(image["src"] == image_info.fetch("medium") && image["width"].to_i == image_info.fetch("width") && image["height"].to_i == image_info.fetch("height"), "Invalid responsive refined figure: #{path}")
      check(image["loading"] == "lazy" && image["srcset"] && image["sizes"], "Missing responsive image attributes: #{path}")
      check(figure.at_css("[data-figure-open]")["href"] == image_info.fetch("large"), "Full-size viewer uses an old figure: #{path}")
      [visual, *%w[small medium large].map { |size| image_info.fetch(size) }].each do |asset|
        check(root.join(asset.delete_prefix("/")).file?, "Missing refined figure asset: #{asset}")
      end
      %w[small medium large].each do |size|
        check(image["srcset"].include?(image_info.fetch(size)), "Incomplete refined figure srcset: #{path}")
      end
      check(root.join(image_info.fetch("medium").delete_prefix("/")).size < 300_000, "Refined default figure exceeds 300 KB: #{path}")
      check(page.at_css(".publication-page .page__content h2 + p").text == record.fetch("contribution_#{language}"), "Reviewed contribution changed or missing: #{path}")
      check(page.css(".publication-page .page__content ul li").map(&:text) == record.fetch("highlights_#{language}"), "Reviewed findings changed or missing: #{path}")
    end
    if english_path == "/publication/2026-urban-form-politico-economic-transition-greater-bay-area"
      check(data.fetch("date") == Date.new(2026, 8, 17) && data.fetch("issue_date") == Date.new(2026, 12, 1), "Urban form online and issue dates must remain distinct")
      check(record.fetch("wu_author_role") == "co_corresponding", "Urban form authorship must match the published PDF")
      check(page.at_css(".publication-page .page__content h2 + p").text == record.fetch("contribution_#{language}"), "Missing reviewed urban form contribution: #{path}")
      check(page.css(".publication-page .page__content ul li").map(&:text) == record.fetch("highlights_#{language}"), "Missing urban form findings or methodological qualifications: #{path}")
      check(page.at_css(".publication-figure figcaption").text == record.fetch("visual_caption_#{language}"), "Missing reviewed urban form figure attribution: #{path}")
    end
  end
end

["/publications/", "/zh/publications/"].each do |path|
  page = html(root, path)
  check_navigation(page, path)
  cards = page.css(".publication-entry")
  check(cards.length == records.length, "Incomplete publication list: #{path}")
  check(page.css("[data-publication-count]").length == 1 && page.at_css(".publication-toolbar [data-publication-count]"), "Publication count must appear once, alongside its filters: #{path}")
  check(page.at_css("[data-publication-count]").text.start_with?(records.length.to_s), "Missing no-JS publication count: #{path}")
  links = cards.map { |entry| entry.at_css(".publication-title a")["href"] }
  check(links.uniq.length == records.length, "Duplicate publications: #{path}")
  groups = page.css(".publication-group")
  check(groups.map { |group| group["data-publication-category"] } == publication_categories.keys, "Unexpected publication grouping: #{path}")
  groups.each do |group|
    category = group["data-publication-category"]
    title_key = path.start_with?("/zh/") ? "title_zh" : "title"
    check(group.at_css("h2").text == publication_categories.fetch(category).fetch(title_key), "Wrong category heading: #{path}")
    actual = group.css(".publication-entry .publication-title a").map { |link| link["href"].delete_prefix("/zh") }
    expected = publications.select { |_, record| record.fetch("category") == category }.sort_by { |_, record| record.fetch("date") }.reverse.map(&:first)
    check(actual == expected, "Incomplete or non-chronological category #{category}: #{path}")
    year_sections = group.css("[data-publication-year-group]")
    expected_years = expected.map { |url| publications.fetch(url).fetch("date").year.to_s }.uniq
    check(year_sections.map { |section| section.at_css(".publication-year-title").text } == expected_years, "Year groups must follow publication dates: #{path}")
    year_sections.each do |section|
      check(section.css(".publication-entry").all? { |entry| publications.fetch(entry.at_css(".publication-title a")["href"].delete_prefix("/zh")).fetch("date").year.to_s == section.at_css("h3").text }, "Publication under wrong year: #{path}")
    end
  end
  year_links = page.css("[data-publication-years] a")
  check(year_links.map { |link| link["href"] } == page.css("[data-publication-category='journal-articles'] [data-publication-year-group]").map { |section| "##{section['id']}" }, "Year navigation must target each journal year once: #{path}")
  check(page.css(".publication-media, .publication-entry img").empty?, "Publication list must be text-only: #{path}")
  cards.each do |entry|
    check(!entry["data-publication-themes"].to_s.empty?, "Missing publication themes")
    record = publications.fetch(entry.at_css(".publication-title a")["href"].delete_prefix("/zh"))
    target = entry.at_css(".publication-title a[data-paper-link]")["href"]
    read = entry.at_css("a.publication-read[data-paper-link]")
    check(record["summary_reviewed"] ? read && read["href"] == target : read.nil?, "Incorrect study link: #{target}")
    back_links = html(root, target).css(".publication-back")
    expected_count = record["summary_reviewed"] || record["visual_reviewed"] ? 2 : 1
    check(back_links.length == expected_count && back_links.all? { |link| link["data-paper-id"] == entry["id"] && link["href"] == path }, "Wrong return anchor: #{target}")
    check(entry.at_css(".publication-authors").text == record.fetch("authors"), "Author emphasis changed the author list: #{path}")
    check(entry.css(".publication-authors strong").map(&:text) == ["Wu, Y."], "PI must be emphasized without highlighting other authors")
    role = entry.at_css(".publication-role")
    known_role = record["wu_author_role"]
    first_author = record.fetch("category") == "journal-articles" && record.fetch("authors").start_with?("Wu, Y.,")
    check(!role.nil? == (!!known_role || first_author), "Missing or unsupported author role: #{record.fetch('title')}")
    check(role.nil? || known_role || ["第一作者", "First author"].include?(role.text), "Corresponding authorship requires verified metadata")
  end
  bytes = page.css(".publication-entry img").sum do |img|
    check(img["loading"] == "lazy" && img["srcset"] && img["width"] && img["height"], "Missing responsive image attributes")
    root.join(img["src"].delete_prefix("/")).size
  end
  check(bytes < 1_000_000, "Publication default images exceed 1 MB: #{bytes}")
  puts "#{path}: #{cards.length} publications; default images #{bytes} bytes"
end

entry_page = html(root, "/")
mark = Nokogiri::XML(root.join("images/favicon.svg").read)
check(mark.at_xpath("//*[local-name()='title']").text == "UTSI", "Missing UTSI brand icon")
manifest = JSON.parse(root.join("images/manifest.json").read)
check(manifest.fetch("short_name") == "UTSI", "Legacy template app identity remains")
manifest.fetch("icons").each do |icon|
  check(root.join("images", icon.fetch("src").split("?").first).file?, "Missing app icon")
end
check(entry_page.at_css("html")["data-language-entry"] == "true", "Missing language entry")
check(entry_page.at_css(".group-wordmark") && entry_page.at_css(".site-city-photo"), "Language entry must use the group identity and licensed city photograph")
check(entry_page.css("[data-language-option]").map { |a| a["href"] }.sort == %w[/en/ /zh/], "Chooser must have working no-JS links")
%w[/en/ /zh/ /about/ /zh/about/ /projects/ /zh/projects/ /people/ /zh/people/ /news/ /zh/news/ /join/ /zh/join/ /research/ /zh/research/ /team/ /zh/team/ /cv/ /zh/cv/ /talks/ /zh/talks/].each do |path|
  page = html(root, path)
  check_navigation(page, path)
  icons = page.css('link[rel="icon"], link[rel="apple-touch-icon"]')
  check(icons.length == 4 && icons.all? { |icon| icon["href"].include?("v=utsi-district-1") }, "Missing versioned site icons: #{path}")
  icons.each { |icon| check(root.join(URI.parse(icon["href"]).path.delete_prefix("/")).file?, "Missing favicon asset") }
  check(page.at_css("[data-language-option]"), "Missing language switch: #{path}")
  check(page.css("script[src]").none? { |script| script["src"].match?(/mathjax|plotly|polyfill/) }, "Unneeded diagram engine on a main page: #{path}")
  expected_alternate = path.start_with?("/zh/") ? path.delete_prefix("/zh") : "/zh#{path}"
  expected_alternate = "/en/" if path == "/zh/"
  expected_alternate = "/zh/" if path == "/en/"
  check(page.at_css("[data-language-option]")["href"] == expected_alternate, "Wrong paired route: #{path}")
  tails = page.css("#site-nav .persist.tail")
  check(tails.length == 1 && tails.first.at_css("[data-language-option]"), "Unstable navigation order after resizing: #{path}")
  menu_button = page.at_css("#site-nav button.nav-toggle")
  check(menu_button && menu_button["type"] == "button" && menu_button["aria-expanded"] == "false", "Missing accessible menu control: #{path}")
  check(page.at_css("##{menu_button['aria-controls']}.hidden-links"), "Menu control has no matching dropdown: #{path}")
  check(page.at_css("#theme-toggle button[type='button'][title][aria-label]"), "Theme control must support native keyboard activation: #{path}")
  page.css("#main a[href], #site-nav a[href]").each do |link|
    href = link["href"].split(/[?#]/).first
    next unless href && href.start_with?("/")
    html(root, href) unless File.extname(href).match?(/\.(png|webp|jpg|pdf)$/)
  end
end

homepage = YAML.safe_load_file("_data/homepage.yml")
research = YAML.safe_load_file("_data/research.yml")
selection = homepage.fetch("selection")
current_year = Date.today.year
first_year = current_year - selection.fetch("recent_years") + 1
role_labels = {
  "first" => {"en" => "First author", "zh" => "第一作者"},
  "corresponding" => {"en" => "Corresponding author", "zh" => "通讯作者"},
  "co_corresponding" => {"en" => "Co-corresponding author", "zh" => "共同通讯作者"}
}
candidates = homepage.fetch("highlights")
check(candidates.uniq { |item| item.fetch("paper") }.size == candidates.size, "Duplicate highlight candidate")
eligible = candidates.select do |item|
  record = publications.fetch(item.fetch("paper"))
  %w[title summary place finding].product(%w[zh en]).each do |field, lang|
    check(!item.fetch("#{field}_#{lang}").strip.empty?, "Missing #{lang} #{field} for #{item.fetch('paper')}")
  end
  record["summary_reviewed"] && record["visual_reviewed"] && !record["authorship_source"].to_s.empty? &&
    role_labels.key?(record["wu_author_role"]) && selection.fetch("allowed_venues").include?(record["venue"]) &&
    (first_year..current_year).cover?(record.fetch("date").year)
end
featured = eligible.first(2)
warn "Review homepage highlights: fewer than two eligible studies next year" if eligible.count { |item| publications.fetch(item.fetch("paper")).fetch("date").year > first_year } < 2
["en", "zh"].each do |language|
  prefix = language == "zh" ? "/zh" : ""
  page = html(root, language == "zh" ? "/zh/" : "/en/")
  check(page.at_css(".group-home-title") && page.css(".sidebar").empty?, "Missing group homepage identity")
  check(page.css("link[rel='stylesheet']").any? { |link| link["href"].match?(%r{/assets/css/main\.css\?v=\d+$}) }, "Missing stylesheet cache version")
  check(page.css("script[src]").any? { |script| script["src"].match?(%r{/assets/js/main\.min\.js\?v=\d+$}) }, "Missing navigation script cache version")
  font_preload = page.at_css("link[rel='preload'][as='font']")
  check(font_preload && font_preload["href"].match?(%r{/assets/webfonts/utsi/utsi-sans\.woff2\?v=\d+$}), "Missing font cache version")
  check(root.join("assets/css/main.css").read.include?(font_preload["href"].split("/").last), "Font preload and stylesheet versions differ")
  check(page.at_css(".home-hero .home-identity") && page.css(".urban-cover").empty?, "Homepage must use the institutional identity")
  check(page.css(".site-city-photo").empty?, "The homepage title must not load a panorama")
  illustration = page.at_css(".home-hero img.home-city-study[fetchpriority='high'][alt='']")
  check(illustration && illustration["sizes"] && illustration["srcset"], "Missing responsive city drawing")
  sources = illustration["srcset"].split(",").map { |src| src.split.first }
  check(sources == %w[/images/site/river-district-840.webp /images/site/river-district-1680.webp], "Unexpected city drawing variants")
  sources.zip([125_000, 450_000]).each do |src, budget|
    check(root.join(src.delete_prefix("/")).size < budget, "City drawing exceeds byte budget: #{src}")
  end
  check(page.at_css("#home-pi img[loading='lazy']"), "Defer the portrait below the studies")
  check(root.join("assets/webfonts/utsi/utsi-sans.woff2").size < 1_500_000, "Site font exceeds budget")
  check(root.join("assets/webfonts/utsi/utsi-titles.woff").size < 20_000, "Title subset exceeds budget")
  check(page.css(".home-highlights-grid .home-highlight").map { |article| article["data-publication"] } == featured.map { |item| item.fetch("paper") }, "Incorrect highlight selection or order")
  check(page.css(".home-highlight img").empty?, "Load full graphical abstracts only on request")
  directory_path = "#{prefix}/sitemap/"
  directory = html(root, directory_path)
  check(page.at_css("footer a[href='#{directory_path}']"), "Missing localized sitemap: #{language}")
  check(directory.at_css("[data-language-option]")["href"] == (prefix.empty? ? "/zh/sitemap/" : "/sitemap/"), "Wrong sitemap language switch")
  expected_urls = %w[about research people publications join projects cv news talks].map { |slug| "#{prefix}/#{slug}/" }
  expected_urls << "/#{language}/"
  check(directory.css(".site-directory a").map { |link| link["href"] }.sort == expected_urls.sort, "Unexpected sitemap entries: #{language}")
  feed_path = "#{prefix}/feed.xml"
  check(page.at_css("link[type='application/atom+xml'][href='#{feed_path}']") && page.at_css("footer a[href='#{feed_path}']"), "Missing publication feed: #{language}")
  feed = Nokogiri::XML(root.join(feed_path.delete_prefix("/")).read) { |xml| xml.strict.nonet }
  entries = feed.xpath("/a:feed/a:entry/a:link", "a" => "http://www.w3.org/2005/Atom")
  check(entries.map { |link| URI(link["href"]).path }.sort == publications.keys.map { |path| "#{prefix}#{path}" }.sort, "Incorrect feed entries: #{language}")
  %w[about join research people publications].each do |slug|
    indexed = html(root, "#{prefix}/#{slug}/")
    check(indexed.at_css("button.return-index[hidden][aria-label]"), "No mobile return control: #{slug}/#{language}")
    anchors = indexed.css(".group-page--indexed .group-page-heading nav a")
    check(anchors.any? && anchors.all? { |link| indexed.at_css(".group-page-body #{link["href"]}") }, "Section index links must resolve in #{slug} (#{language})")
  end
  projects = html(root, "#{prefix}/projects/")
  check(projects.css(".group-project").length == 4, "Missing verified projects")
  check(projects.css(".group-project h3 + p").length == 4, "Missing project descriptions: #{language}")
  check(html(root, "#{prefix}/people/").at_css(".group-person img"), "Missing PI profile")
  students = YAML.safe_load_file("_data/students.yml")
  people = html(root, "#{prefix}/people/")
  member_names_note = YAML.safe_load_file("_data/group.yml").fetch(language).fetch("member_names_note")
  check(people.at_css(".people-names-note").text == member_names_note, "Missing member display-name policy")
  yin = students.find { |student| student.fetch("id") == "yin" }
  check(yin.fetch("quote_#{language}") == "🌷", "Yin's chosen personal reflection must be preserved")
  check(people.css(".group-student").length == students.length, "Missing student profiles: #{language}")
  check(students.map { |student| student.fetch("id") }.sort == %w[d deng l q t x y yin z], "Incorrect student roster")
  { "t" => ["T 同学", "Y. T."], "x" => ["X 同学", "Q. X."], "y" => ["Y 同学", "Z. Y."] }.each do |id, names|
    student = students.find { |member| member.fetch("id") == id }
    check(student.fetch("name_#{language}") == names[language == "zh" ? 0 : 1], "Incorrect localized anonymous display name")
  end
  check(people.css(".group-student-grid").length == 2, "Missing two-column member groups")
  check(people.css(".people-sections a").all? { |a| people.at_css(a["href"]) }, "Broken people section navigation")
  %w[王小明 李小华 滕雅婷 谢强].each do |name|
    check(!people.at_css(".group-page-body").text.include?(name), "Example or non-public display name on people page")
  end
  check(students.all? { |student| %w[current alumni].include?(student.fetch("status")) }, "Unknown student status")
  %w[current alumni].each do |status|
    check(people.css("[data-student-group='#{status}'] .group-student").length == students.count { |student| student.fetch("status") == status }, "Incorrect #{status} student grouping: #{language}")
  end
  students.each do |student|
    profile = people.at_css("[data-student='#{student.fetch('id')}']")
    check(profile.at_css("h3").text == student.fetch("name_#{language}"), "Incorrect display name")
    check(profile.at_css(".group-meta").text == student.fetch("cohort_#{language}"), "Incorrect student cohort")
    check(profile.css("li").map(&:text) == student.fetch("details_#{language}"), "Incorrect student details")
    expected_years = [student.fetch("joined"), student["left"]].compact.map(&:to_s)
    check(profile.css(".group-period time").map(&:text) == expected_years, "Incorrect time with the group")
    check(student.fetch("joined").is_a?(Integer), "Missing verified joining year")
    if student["dest_#{language}"]
      dest = profile.at_css(".group-dest")
      check(dest && dest.text == student.fetch("dest_#{language}"), "Incorrect student destination")
    end
    if student["quote_#{language}"]
      quote = profile.at_css(".group-quote")
      check(quote && quote.text.include?(student.fetch("quote_#{language}")), "Incorrect student quote")
      reflection = profile.at_css("details.group-reflection")
      check(reflection && !reflection.key?("open") && reflection.at_css("summary"), "Personal reflection must be accessible and initially collapsed")
    end
    if student["photo"]
      photo = profile.at_css(".group-student-id img")
      check(photo && photo["src"] == student.fetch("photo") && photo["alt"] == student.fetch("name_#{language}"), "Incorrect student photo")
      check(root.join(photo["src"].delete_prefix("/")).size < 300_000, "Student photo exceeds image budget")
    end
    if student["paper"]
      check(publications.key?(student["paper"]), "Unknown student publication")
      check(profile.at_css("a")["href"] == "#{prefix}#{student['paper']}", "Wrong student paper language")
    else
      check(profile.css("a").empty?, "Unverified student publication link")
    end
  end
  expected_cohorts = YAML.safe_load_file("_data/group.yml").fetch("admissions").map { |cohort| cohort.fetch("year") }
  join_page = html(root, "#{prefix}/join/")
  values = YAML.safe_load_file("_data/group.yml").fetch("research_values")
  check(join_page.css(".join-value h3").map(&:text) == %w[Understand Think Study Inspire], "Incorrect UTSI research and growth principles")
  check(join_page.css(".join-value-label").map(&:text) == values.map { |value| value.fetch("label_#{language}") }, "Incorrect translated principle labels")
  check(join_page.css(".join-value-description").map(&:text) == values.map { |value| value.fetch("description_#{language}") }, "Incorrect translated principle descriptions")
  join_order = join_page.css(".group-page-body > .group-intro, .join-overview > section, .group-page-body > .join-values").map { |element| element["class"].split.first }
  check(join_order == %w[group-intro join-admissions join-contact group-section group-section join-values], "Join page sections out of order")
  check(join_page.at_css(".join-contact a[href='mailto:yangyi.wu@whu.edu.cn']"), "Contact must be next to admissions")
  check(join_page.at_css(".join-admissions a[href='https://wdyz.whu.edu.cn/']"), "Missing university admissions portal")
  check(join_page.at_css(".training-links a[href='#{prefix}/about/#students']"), "Missing faculty-student research link")
  join_copy = YAML.safe_load_file("_data/group.yml").fetch(language)
  check(join_page.css(".group-section p").any? { |p| p.text == join_copy.fetch("assistant") }, "Missing research assistant note")
  check(join_page.css(".group-section p").any? { |p| p.text == join_copy.fetch("exchange") }, "Missing academic exchange note")
  check(join_page.at_css(".join-admissions .join-note").text == join_copy.fetch("recruitment_note"), "Missing university admissions qualification")
  check(html(root, "#{prefix}/join/").css(".group-admissions dt").map(&:text) == expected_cohorts, "Admissions page differs from shared data")
  check(page.css(".profile-lead span").map(&:text) == homepage.fetch(language).fetch("lead"), "Wrong homepage introduction: #{language}")
  check(page.css(".home-introduction").empty?, "Legacy introduction block must not return")
  group_data = YAML.safe_load_file("_data/group.yml").fetch(language)
  pi_profile = page.at_css("#home-pi")
  check(pi_profile.at_css(".home-pi-links") && pi_profile.css(".home-pi-person nav").empty?, "PI contact links must follow the PI identity")
  check(pi_profile.at_css(".home-pi-person > img + .home-pi-identity #home-pi-name"), "PI identity must follow the portrait")
  check(pi_profile && pi_profile.at_css("h2").text == group_data.fetch("pi_name"), "Missing homepage PI identity")
  check(pi_profile.at_css("img")["src"] == people.at_css(".group-person img")["src"], "Homepage must use the approved PI photograph")
  check(pi_profile.at_css(".home-pi-role").text.include?(group_data.fetch("pi_role")) && pi_profile.at_css(".home-pi-role").text.include?(group_data.fetch("affiliation")), "Missing PI role or affiliation")
  check(page.css(".home-about .home-pi-topic p").map(&:text) == %w[pi_statement pi_approach pi_data].map { |key| homepage.fetch(language).fetch(key) }, "Missing group research focus, methods or data")
  expected_pi_topics = language == "zh" ? ["研究关注", "研究方法", "数据与尺度"] : ["Research focus", "Research methods", "Data and scales"]
  check(page.css(".home-about .home-pi-topic h3").map(&:text) == expected_pi_topics, "Group research topics must correspond across languages")
  home_anchors = page.css(".home-hero-actions a").map { |a| a["href"] }
  first_anchor = featured.empty? ? "#{prefix}/publications/" : "#home-highlights-title"
  check(home_anchors == [first_anchor, "#home-pi", "#home-research-title"] && home_anchors.grep(/^#/).all? { |id| page.at_css(id) }, "Missing homepage jump links: #{language}")
  check(page.at_css("#home-about-title a")["href"] == "#{prefix}/about/", "Missing localized group overview")
  check(page.at_css(".group-home-title").text == group_data.fetch("name"), "Incorrect localized group name")
  [pi_profile, people.at_css(".group-person")].each do |profile|
    image = profile.at_css("img")
    check(image["alt"] == group_data.fetch("pi_name") && image["sizes"], "Missing portrait attributes: #{language}")
    variants = image["srcset"].to_s.split(",").map { |item| item.split.first }
    check(variants.length == 3 && variants.include?(image["src"]), "Incorrect responsive portrait sources")
    variants.each { |src| check(root.join(src.delete_prefix("/")).size < 60_000, "Oversized portrait: #{src}") }
  end
  check(pi_profile.css(".home-pi-links a").map { |a| a["href"] } == ["#{prefix}/cv/", YAML.safe_load_file("_config.yml", aliases: true).fetch("author").fetch("googlescholar"), "mailto:yangyi.wu@whu.edu.cn"], "Incomplete homepage PI links")
  section_order = page.css(".home-content > section, .home-content > .home-bottom-grid").map { |section| section["class"].split.last }
  expected_order = %w[home-about home-research home-section]
  expected_order.unshift("home-selected") unless featured.empty?
  check(section_order == expected_order, "Research highlights lead into the group and PI, framework and news")
  check(page.at_css(".home-about .home-profile #home-pi") && page.css(".home-introduction #home-pi").empty?, "PI card must sit beside the group introduction")
  check(page.css(".home-values").length == 1 && page.at_css(".home-contact .home-values a")["href"] == "#{prefix}/join/#join-values-title", "Research values must sit with students and collaboration")
  check(page.at_css("#home-research-title").text == (language == "zh" ? "研究主线" : "Research framework"), "Wrong framework heading")
  check(page.at_css("#home-highlights-title").text == (language == "zh" ? "研究亮点" : "Research highlights"), "Wrong highlights heading") unless featured.empty?
  admissions = YAML.safe_load_file("_data/group.yml").fetch("admissions")
  check(page.css(".home-admissions strong").map { |el| el.text[/\d{4}/] } == expected_cohorts, "Outdated admissions years")
  admissions.zip(page.css(".home-admissions")).each do |cohort, row|
    check(row.text.include?(cohort.fetch(language)), "Homepage admissions differ from the shared data")
  end
  check(page.at_css(".home-phd-note").text == group_data.fetch("recruitment_note"), "Missing admissions qualification")
  %w[pi_statement pi_approach pi_data invitation].each do |key|
    check(page.css(".home-content p").any? { |p| p.text == homepage.fetch(language).fetch(key) }, "Missing homepage #{key}: #{language}")
  end
  research_page = html(root, "#{prefix}/research/")
  group = YAML.safe_load_file("_data/group.yml")
  join_title = group.fetch("pages").fetch("join").fetch(language)
  check(page.at_css("#home-contact-title").text == join_title && join_page.at_css("h1").text == join_title, "Homepage and destination must use the same section label")
  news_page = html(root, "#{prefix}/news/")
  home_path = language == "zh" ? "/zh/" : "/en/"
  check(news_page.at_css(".section-back a")["href"] == "#{home_path}#home-news-title", "News must return to the homepage news section")
  check(html(root, "#{prefix}/talks/").at_css(".section-back a")["href"] == "#{prefix}/news/", "Academic events must link to the news archive")
  [[page, 4], [news_page, group.fetch("news").length]].each do |news_container, limit|
    expected_news = group.fetch("news").first(limit)
    expected_dates = expected_news.map do |item|
      date = item.fetch("date")
      language == "en" && date.match?(/\A\d{4}\.\d{2}\z/) ? Date.strptime(date, "%Y.%m").strftime("%b %Y") : date
    end
    check(news_container.css(".group-news time").map(&:text) == expected_dates, "News dates must respect language and known precision: #{language}")
    check(news_container.css(".group-news a").map(&:text) == expected_news.map { |item| item.fetch("title_#{language}") }, "News titles differ from shared bilingual data")
    news_container.css(".group-news a").zip(expected_news).each do |link, item|
      check(link["href"] == prefix + item.fetch("url"), "Wrong news destination: #{link['href']}")
      next unless item["url"].start_with?("/talks/")
      dest, anchor = link["href"].split("#")
      check(anchor && html(root, dest).at_css(".service-list ##{anchor}"), "Missing event target: #{link['href']}")
    end
  end
  if language == "zh"
    check(page.css(".home-admissions").map(&:text) == admissions.map { |cohort| "#{cohort.fetch('year')} 级 #{cohort.fetch('zh')}" }, "Repeated or broken Chinese admissions wording")
    check(!html(root, "/zh/talks/").at_css("#main").text.include?("（Chair）"), "Redundant English session-chair label remains in Chinese")
  else
    check(news_page.at_css(".group-news").text.include?("Urban Sprawl entry published"), "Encyclopedia item must be called an entry")
    check(!news_page.at_css(".group-news").text.include?("digital age"), "Digital and intelligent technologies must both be represented")
    cv_page = html(root, "/cv/")
    check(cv_page.css("#main a").any? { |a| a["href"] == "/join/" && a.text == join_title }, "CV must use the current admissions section label")
  end
  check(research_page.css(".research-sections a").length == 5, "Missing research section navigation")
  check(research_page.css(".research-sections a").all? { |a| research_page.at_css(a["href"]) }, "Broken research section anchor")
  check(research_page.css("#research-methods p").map(&:text) == [homepage.fetch(language).fetch("methods"), homepage.fetch(language).fetch("data_analysis"), group.fetch(language).fetch("methods")], "Methods and data must be preserved in Research")
  check(research_page.css("p").any? { |p| p.text == homepage.fetch(language).fetch("research_intro") }, "Research framework must be preserved in Research")
  project_links = research_page.css(".research-project-list h3 a")
  check(project_links.map(&:text) == group.fetch("projects").map { |project| project.fetch("title_#{language}") }, "Missing research project titles")
  check(project_links.map { |a| a["href"] } == group.fetch("projects").map { |project| "#{prefix}/projects/##{project.fetch('id')}" }, "Incorrect project entry points")
  check(project_links.all? { |a| projects.at_css("##{a['href'].split('#').last}") }, "Broken project detail anchor")
  check(projects.at_css(".section-back a")["href"] == "#{prefix}/research/#research-projects", "Missing return from project details")
  check(page.at_css("#home-news-title + a")["href"] == "#{prefix}/news/", "Missing homepage news archive link")
  about_page = html(root, "#{prefix}/about/")
  city_photo = about_page.at_css(".about-evidence .about-place img")
  photo_data = YAML.safe_load_file("_data/site_visual.yml").fetch("about_photo")
  check(city_photo && city_photo["loading"] == "lazy" && city_photo["srcset"] && city_photo["sizes"] != "100vw", "Missing responsive project photograph")
  check(city_photo["src"] != entry_page.at_css(".site-city-photo")["src"], "About and entry should use distinct city photographs")
  check(city_photo["src"] == photo_data.fetch("large") && city_photo["alt"] == photo_data.fetch("alt_#{language}"), "Wrong About photograph or description")
  check(root.join(city_photo["src"].delete_prefix("/")).size < 500_000, "Project photograph exceeds image budget")
  check(about_page.css(".about-place .photo-credit a").map { |link| link["href"] } == photo_data.values_at("source", "license_url"), "Missing photographer and license credits")
  check(!about_page.at_css(".group-page-body").text.include?(group.fetch(language).fetch("methods")), "Duplicated methods in About")
  check(about_page.css(".section-links a").map { |a| a["href"] } == %w[research people join].map { |slug| "#{prefix}/#{slug}/" }, "Missing group introduction entry points")
  lead_project = group.fetch("projects").find { |project| project["lead"] }
  check(about_page.at_css(".about-project a")["href"] == "#{prefix}/projects/##{lead_project.fetch('id')}", "About must link to the verified lead project")
  group.fetch("student_research").each do |example|
    student = students.find { |member| member.fetch("id") == example.fetch("student") }
    entry = about_page.at_css("[data-student-research='#{student.fetch('id')}']")
    check(entry && entry.at_css("a")["href"] == "#{prefix}#{student.fetch('paper')}", "Student research must use the member's verified publication")
    check(entry.at_css("span").text.start_with?(student.fetch("name_#{language}")), "About must respect preferred member names")
  end
  lead_project = group.fetch("projects").find { |project| project["lead"] }
  check(about_page.at_css(".about-project a")["href"] == "#{prefix}/projects/##{lead_project.fetch('id')}", "About must link to the verified lead project")
  group.fetch("student_research").each do |example|
    student = students.find { |member| member.fetch("id") == example.fetch("student") }
    entry = about_page.at_css("[data-student-research='#{student.fetch('id')}']")
    check(entry && entry.at_css("a")["href"] == "#{prefix}#{student.fetch('paper')}", "Student research must use the member's verified publication")
    check(entry.at_css("span").text.start_with?(student.fetch("name_#{language}")), "About must respect preferred member names")
  end
  cv_page = html(root, "#{prefix}/cv/")
  check(cv_page.css("h1").length == 1 && cv_page.at_css(".cv-print"), "Expected one CV heading and print control")
  check(cv_page.css(".cv-education li span").map(&:text) == group.fetch("education").map { |d| d.fetch(language) }, "Missing degrees: #{language}")
  check(cv_page.css(".cv-projects li").length == group.fetch("projects").length, "Missing CV project: #{language}")
  check(cv_page.css(".cv-bibliography li").length == publications.size, "Incomplete printable CV: #{language}")
  check(cv_page.css(".cv-selection li").length.between?(2, 5), "Check the selected CV papers: #{language}")
  events = Dir.glob("_talks/*.md").map do |source|
    YAML.safe_load(File.read(source, encoding: "UTF-8").split(/^---\s*$\n?/)[1], permitted_classes: [Date])
  end.sort_by { |event| event.fetch("date") }.reverse
  [cv_page, html(root, "#{prefix}/talks/")].each do |document|
    items = document.css(".service-list li")
    check(items.map { |li| li.at_css("time")["datetime"] } == events.map { |event| event.fetch("date").to_s }, "Wrong events in #{language}")
    items.zip(events).each do |item, event|
      check(item.text.include?(event.fetch("event_#{language}")), "Missing translated service: #{event.fetch('date')}")
    end
  end
  admissions.each do |cohort|
    check(cv_page.at_css("#main").text.include?(cohort.fetch(language)), "CV admissions must use the shared current information")
  end
  check(cv_page.at_css(".group-page--inner") && cv_page.css(".sidebar").empty?, "CV must share the site page layout")
  research.each_with_index do |theme, index|
    section = page.at_css("[data-research-theme='#{theme.fetch('id')}']")
    check(section && section.at_css("h3 a").text == theme.fetch("title_#{language}"), "Inconsistent homepage research theme: #{language}")
    check(section.at_css("h3 a")["href"] == "#{prefix}/research/##{theme.fetch('id')}", "Wrong research theme link: #{language}")
    check(section.at_css(".home-theme-step").text == format("%02d", index + 1), "Incorrect research framework sequence")
    diagram = section.at_css("svg.research-diagram[role='img']")
    check(diagram && diagram.at_css("title")["id"] == diagram["aria-labelledby"], "Missing labelled research diagram")
    check(diagram.css("text").length >= 2, "Missing research diagram labels")
    check(section.at_css(".home-theme-question").text == theme.fetch("home_question_#{language}"), "Missing homepage research question: #{language}")
    check(section.at_css(".home-theme-overview").text == theme.fetch("home_context_#{language}"), "Missing homepage research context: #{language}")
    check(section.css(".home-theme-context, .home-theme-focus").empty?, "Homepage research should be concise")
    check(theme.fetch("focus_zh").length == theme.fetch("focus_en").length, "Unpaired research topics")
    examples = theme.fetch("papers").select { |paper| paper["home_example"] }
    check(examples.one?, "Choose one published example per research theme: #{theme.fetch('id')}")
    example_path = examples.first.fetch("path")
    record = publications.fetch(example_path)
    example_link = section.at_css(".home-theme-paper")
    check(example_link && example_link["href"] == "#{prefix}#{example_path}", "Wrong research example link: #{language}")
    check(example_link.at_css("cite").text == record.fetch("venue") && example_link.text.include?(record.fetch("date").year.to_s), "Wrong research example metadata: #{example_path}")
    detail = research_page.at_css("##{theme.fetch('id')}")
    check(detail && detail.at_css("h2").text == theme.fetch("title_#{language}"), "Missing research theme anchor: #{language}")
    check(detail.at_css(".research-question").text == theme.fetch("question_#{language}"), "Missing research question: #{language}")
    check(detail.css(".research-focus li").map(&:text) == theme.fetch("focus_#{language}"), "Detailed topics must remain in Research")
    check(detail.css(".research-discussion p").map(&:text) == theme.fetch("paragraphs_#{language}"), "Missing research discussion: #{language}")
    check(detail.css(".research-argument").map(&:text) == theme.fetch("arguments_#{language}"), "Unpaired research subheadings: #{language}")
    detail.css(".research-discussion").each_with_index do |row, idx|
      expected = theme.fetch("papers").select { |reading| reading.fetch("paragraph") == idx + 1 }
      check(!expected.empty? && row.css(".research-papers a").map(&:text) == expected.map { |reading| reading.fetch("title_#{language}") }, "Mismatched papers for #{theme['id']}, paragraph #{idx + 1}")
    end
    check(detail.css(".research-discussion p").all? { |paragraph| paragraph.text.length < (language == 'zh' ? 200 : 600) }, "Research paragraphs too long for mobile reading: #{language}")
    links = detail.css(".research-papers a").map { |a| a["href"] }
    check(links == theme.fetch("papers").map { |reading| "#{prefix}#{reading.fetch('path')}" }, "Incorrect theme publications: #{language}")
    check(detail.css(".research-papers a").map(&:text) == theme.fetch("papers").map { |reading| reading.fetch("title_#{language}") }, "Missing localized research labels: #{language}")
    theme.fetch("papers").each { |reading| check(publications.key?(reading.fetch('path')), "Unknown research publication: #{reading.fetch('path')}") }
    check(cv_page.css("#main a").any? { |a| a.text == theme.fetch("title_#{language}") && a["href"] == "#{prefix}/research/##{theme.fetch('id')}" }, "Inconsistent CV research theme: #{language}")
  end
  unless featured.empty?
    check(page.css("dialog[data-figure-viewer]").one? && page.css("script[src*='figure-viewer.js']").one?, "Homepage figures must share one viewer: #{language}")
  end
  featured.each do |highlight|
    record = publications.fetch(highlight.fetch("paper"))
    year = record.fetch("date").year
    check((first_year..current_year).cover?(year), "Homepage paper outside #{first_year}-#{current_year}: #{highlight.fetch('paper')}")
    role = record["wu_author_role"]
    check(role_labels.key?(role), "Homepage requires first or corresponding authorship: #{highlight.fetch('paper')}")
    check(!record.fetch("authorship_source", "").empty?, "Unverified homepage authorship: #{highlight.fetch('paper')}")
    entry = page.at_css(".home-highlight[data-publication='#{highlight.fetch('paper')}']")
    check(entry && entry.at_css("h3 a").text == highlight.fetch("title_#{language}"), "Untranslated homepage highlight: #{language}")
    check(entry.at_css("h3 a")["href"] == "#{prefix}#{highlight.fetch('paper')}", "Wrong homepage publication link: #{language}")
    check(entry.at_css(".home-highlight-summary").text == highlight.fetch("summary_#{language}"), "Missing homepage contribution: #{language}")
    check(entry.at_css(".home-highlight-evidence strong").text == highlight.fetch("place_#{language}"), "Wrong highlight study area")
    check(entry.at_css(".home-highlight-evidence span").text == highlight.fetch("finding_#{language}"), "Missing highlight evidence")
    check(entry.at_css(".home-study-links .text-link")["href"] == entry.at_css("h3 a")["href"], "Highlight must open the localized study")
    figure = entry.at_css(".home-study-links [data-figure-open]")
    image_info = publication_images.fetch(record.fetch("visual"))
    check(figure && figure["href"] == image_info.fetch("large"), "Unexpected graphical abstract")
    check(figure["data-figure-alt"] == record.fetch("visual_alt_#{language}"), "Missing translated graphical abstract description")
    check(root.join(figure["href"].delete_prefix("/")).file?, "Missing full-size graphical abstract")
    venue = entry.at_css(".home-highlight-source i").text
    check(selection.fetch("allowed_venues").include?(venue), "Unapproved homepage journal: #{venue}")
    check(entry.at_css(".home-highlight-source").text.strip == "#{venue} · #{year} · #{role_labels.fetch(role).fetch(language)}", "Incorrect homepage authorship label: #{language}")
    if role == "first"
      paper = html(root, "#{prefix}#{highlight.fetch('paper')}")
      check(paper.at_css(".publication-authors").text.start_with?("Wu, Y.,"), "Incorrect first-author label: #{highlight.fetch('paper')}")
    end
  end
  check(page.css(".publication-entry").empty?, "Homepage repeats the full publication archive: #{language}")
  check(page.css(".home-research-areas section").length == 3, "Missing homepage research areas: #{language}")
end

Dir.glob(root.join("**/*.html")).each do |file|
  page = Nokogiri::HTML(File.read(file, encoding: "UTF-8"))
  page.css('link[rel="stylesheet"][href], script[src], img[src]').each do |asset|
    url = asset['href'] || asset['src']
    check(!url.match?(%r{\Ahttps?://(?:yangyi-wu\.github\.io|(?:www\.)?yangyi-wu\.com)/}i), "Site assets must load from the current origin: #{file}: #{url}")
  end
  forbidden = ["考察", "纳入"]
  check(forbidden.none? { |word| page.css("#main").text.include?(word) }, "Disallowed Chinese wording: #{file}")
  page.css("script:not([src])").each do |script|
    next if script["type"] == "application/ld+json" || !checked_scripts.add?(script.text)
    mode = script["type"] == "module" ? "module" : "commonjs"
    _, error, status = Open3.capture3(node, "--input-type=#{mode}", "--check", stdin_data: script.text)
    check(status.success?, "Broken inline script after HTML compression in #{file}: #{error}")
  end
end
puts "PASS: bilingual publication routes, navigation, reviewed content, links, image budget and production inline scripts."
