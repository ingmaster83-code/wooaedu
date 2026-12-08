# frozen_string_literal: true
# 우아평생교육 시군구 · 시군구×시설유형 페이지 설정
require 'json'
require_relative 'hub_common'

module WooaHubSite
  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      file = File.join(site.source, '_rawdata/facilities.json')
      return unless File.exist?(file)

      raw = JSON.parse(File.read(file, encoding: 'utf-8')).reject { |r| r['slug'].to_s.empty? }
      items = raw.map do |f|
        extra = []
        year = f['regDate'].to_s[0, 4].to_i
        extra << "#{year}년 등록" if year > 1900
        extra << '원격(온라인) 교육' if f['isRemote'].to_s.casecmp?('true')
        extra << '학력인정' if f['acbgYn'] == 'Y'
        { name: f['orgName'], url: "/facility/#{f['slug']}/", sido: f['doShort'], sido_slug: f['doShort'],
          city: f['sigungu'].to_s, cat: f['type'], cat_slug: WooaHub.slugify(f['type']), addr: f['addr'],
          phone: f['tel'], lat: nil, lng: nil, extra: extra.join(' · '), raw: f }
      end

      builder = WooaHub::Builder.new(site, items, conf)
      n = builder.build
      WooaHub.link_regions(site, items, builder, 'do_name')
      Jekyll.logger.info 'HubGenerator:', "시군구·유형 페이지 #{n}개"
    end

    private

    def conf
      {
        noun: '평생교육시설',
        cat_label: '시설 유형',
        combo_label: ->(cat) { cat.include?('평생교육시설') ? cat : "#{cat} 평생교육시설" },
        source: '전국평생교육시설정보표준데이터 기준입니다. 개설 강좌·수강료·운영 여부는 시설에 직접 확인하세요.',
        stats: method(:stats),
        sigungu_faq: method(:sigungu_faq),
        combo_faq: method(:combo_faq)
      }
    end

    def stats(list)
      lines = []
      remote = list.count { |i| i[:raw]['isRemote'].to_s.casecmp?('true') }
      lines << "원격(온라인) 교육 시설: #{remote}곳" if remote.positive?
      acbg = list.count { |i| i[:raw]['acbgYn'] == 'Y' }
      lines << "학력인정 시설: #{acbg}곳" if acbg.positive?
      offices = WooaHub.tally(list.map { |i| i[:raw]['eduOffice'] }).first(3)
      lines << "관할 교육청: #{offices.map { |o, n| "#{o} #{n}곳" }.join(', ')}" unless offices.empty?
      dated = list.select { |i| i[:raw]['regDate'].to_s[0, 4].to_i > 1900 }
      if dated.size >= 2
        first = dated.min_by { |i| i[:raw]['regDate'].to_s }
        last = dated.max_by { |i| i[:raw]['regDate'].to_s }
        lines << "가장 먼저 등록된 곳: #{first[:name]} (#{first[:raw]['regDate'][0, 4]}년)"
        lines << "가장 최근 등록된 곳: #{last[:name]} (#{last[:raw]['regDate'][0, 4]}년)"
      end
      return '' if lines.empty?

      %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
    end

    def sigungu_faq(_sido, city, list, cats)
      [
        ["#{city}에 등록된 평생교육시설은 몇 곳인가요?", "#{list.size}곳입니다. #{cats.first(4).map { |c, n| "#{c} #{n}곳" }.join(', ')}입니다."],
        ['등록된 평생교육시설인지 어떻게 확인하나요?', '이 목록은 공공데이터에 등록된 시설입니다. 최신 등록 상태는 관할 교육청에 확인할 수 있습니다.'],
        ['수강 전에 확인할 것은?', '수강료와 환불 규정, 학점·자격 인정 여부를 확인하세요.']
      ]
    end

    def combo_faq(_sido, city, cat, list, _near)
      names = list.first(5).map { |i| i[:name] }.join(', ')
      [
        ["#{city}의 #{cat} 시설은 몇 곳인가요?", "#{list.size}곳이 확인됩니다. #{names}#{list.size > 5 ? ' 등' : ''}입니다."],
        ['등록된 시설인지 어떻게 확인하나요?', '최신 등록 상태는 관할 교육청에 확인할 수 있습니다.'],
        ['수강 전에 확인할 것은?', '수강료와 환불 규정, 학점·자격 인정 여부를 확인하세요.']
      ]
    end
  end
end
