module AcademicSite
  class BilingualPublications < Jekyll::Generator
    safe true
    priority :normal

    def generate(site)
      records = site.data.fetch("publication_records", {})
      scholar = site.data.fetch("scholar", {})
      site.collections.fetch("publications").docs.each do |doc|
        doc.data.merge!(records.fetch(doc.basename_without_ext, {}))
        doc.data["research_themes"] = site.data.fetch("publication_themes").fetch(doc.basename_without_ext)
        theme_names = site.data.fetch("research").select { |theme| doc.data["research_themes"].include?(theme["id"]) }
        doc.data["search_text"] = [
          doc.data.values_at("title", "authors", "venue", "doi"), doc.date.year,
          site.data["group"]["en"]["pi_name"], site.data["group"]["zh"]["pi_name"],
          (doc.data.values_at("contribution_zh", "contribution_en", "highlights_zh", "highlights_en") if doc.data["summary_reviewed"]),
          theme_names.map { |theme| theme.values_at("title_zh", "title_en") }
        ].flatten.compact.join(" ")
        scholar_record = scholar.fetch("publications", {})[doc.basename_without_ext]
        if scholar_record
          doc.data["scholar_url"] = "https://scholar.google.com/citations?view_op=view_citation&user=#{scholar.fetch('profile_id')}&citation_for_view=#{scholar.fetch('profile_id')}:#{scholar_record.fetch('id')}"
        end
        doc.data["lang"] = "en"
        doc.data["layout"] = "publication"
        doc.data["alternate_url"] = "/zh#{doc.url}"
        doc.data["publication_url"] = doc.url

        translated = Jekyll::PageWithoutAFile.new(site, site.source, "", "translated-#{doc.basename_without_ext}.html")
        translated.content = doc.content
        translated.data = doc.data.merge(
          "lang" => "zh", "permalink" => "/zh#{doc.url}",
          "alternate_url" => doc.url, "author_profile" => true
        )
        site.pages << translated
      end

      %w[/en/ /publications/ /research/ /team/ /cv/ /talks/].each do |path|
        english = site.pages.find { |page| page.url == path }
        chinese_path = path == "/en/" ? "/zh/" : "/zh#{path}"
        chinese = site.pages.find { |page| page.url == chinese_path }
        next unless english && chinese
        english.data["alternate_url"] = chinese.url
        chinese.data["alternate_url"] = english.url
      end
    end
  end
end
