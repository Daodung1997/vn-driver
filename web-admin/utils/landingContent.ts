import type { LocaleCode } from '~/utils/i18n'

export const landingContent: Record<LocaleCode, Record<string, any>> = {
  vi: {
    navServices: 'Dịch vụ chính',
    navComparison: 'So sánh DX',
    navProductTour: 'Tính năng App',
    navEcosystem: 'Hệ sinh thái 3 App',
    navScreening: 'Chuẩn Tài xế',
    navFaq: 'Câu hỏi FAQ',
    btnConsoleLogin: 'Cổng Điều Phối',
    btnOpenDashboard: 'Bảng Điều Phối',
    btnGetQuote: 'Nhận Tư vấn & Demo',

    heroBadge: 'NỀN TẢNG ĐIỀU PHỐI XE & TÀI XẾ DOANH NGHIỆP BẰNG APP & AI',
    heroTitle1: 'An toàn, Minh bạch và Tối ưu hơn',
    heroTitleHighlight: 'với Công nghệ Điều phối Thông minh.',
    heroDesc:
      'Giải pháp trọn gói cung ứng xe & tài xế chuyên nghiệp, quản lý đội xe công ty theo khung giờ dùng chung và dẫn đường đa chặng cho khối doanh nghiệp FDI Nhật Bản, Hàn Quốc, Quốc tế và Tập đoàn Việt Nam tại Hà Nội, Hải Phòng, Bắc Ninh, TP.HCM, Bình Dương & Đà Nẵng.',
    heroCtaPrimary: 'Đăng ký Tư vấn & Báo giá',
    heroCtaSecondary: 'Trải nghiệm ngay 3 Ứng dụng',
    heroDownloadApk: 'Tải VnDriveZ Driver (.APK)',
    heroStats: [
      { value: '99.8%', label: 'Tỷ lệ đón đúng giờ cam kết' },
      { value: 'VI • EN • JA', label: 'Chat dịch tự động 3 ngôn ngữ' },
      { value: '-32%', label: 'Tiết kiệm chi phí vận hành & OT' },
      { value: '100%', label: 'Đối soát kép GPS & Odometer' }
    ],

    mockLiveTag: 'TRỰC TUYẾN • HÀ NỘI → KCN THĂNG LONG',
    mockVehicleTitle: '30K-888.99 • Toyota Camry 2.5Q (Xe Cố định TGĐ)',
    mockDriverSub: 'TX Nguyễn Văn Hùng • Điểm an toàn 98/100 • Đã xác thực Selfie S3',
    mockKmBadge: '42.6 km GPS • Khớp ODO 100%',
    mockParkedBadge: 'Giám sát Đỗ chờ: BẬT (<50m)',
    mockChatTitle: 'Chat Tự động dịch Nhật ⇄ Việt',
    mockChatJa: '🇯🇵 田中社長: あと5分でロビーに降ります。正面玄関にお願いします。',
    mockChatVi: '🇻🇳 Bản dịch tự động: 5 phút nữa tôi xuống sảnh. Vui lòng đón tại cổng chính nhé.',
    mockSlotsTitle: 'Xe Dùng chung 30H-777.55 (Chia ca nối tiếp chống trùng lịch)',

    secServicesTag: 'LÝ DO DOANH NGHIỆP CHỌN VNDRIVEZ',
    secServicesTitle: '4 trụ cột giải quyết trọn vẹn bài toán xe & tài xế doanh nghiệp',
    secServicesSub:
      'Kết hợp chất lượng phục vụ chuẩn Nhật Bản với nền tảng phần mềm DX hiện đại (Rust Realtime + Nuxt 3 + Flutter iOS/Android).',
    servicesCards: [
      {
        badge: '01 • TRỌN GÓI A–Z',
        title: 'Xe, Bảo hiểm & Tài xế — Quản lý trong một hợp đồng duy nhất',
        desc: 'Không còn phải làm việc rời rạc với công ty thuê xe, đơn vị cung ứng tài xế và hãng bảo hiểm. VnDriveZ vận hành trọn gói xe 4–45 chỗ, đăng kiểm, bảo dưỡng và đội ngũ lái xe chuyên nghiệp.'
      },
      {
        badge: '02 • LINH HOẠT MÔ HÌNH',
        title: 'Xe Cố định Giám đốc (1-1) & Xe Dùng chung Chia khung giờ',
        desc: 'Đáp ứng đồng thời xe chuyên biệt hàng tháng cho Chuyên gia/TGĐ, xe chia ca nối tiếp (08h–09h, 09h–10h...) cho nhiều nhân viên cùng khai thác không đè lịch, và xe đón khách VIP sân bay.'
      },
      {
        badge: '03 • TỐI ƯU CHI PHÍ DX',
        title: 'Loại bỏ hoàn toàn OT ảo & thất thoát nhiên liệu bằng App',
        desc: 'Chấm công GPS kèm ảnh Selfie lưu trữ AWS S3, đối soát tự động quãng đường GPS với đồng hồ Odometer đầu/cuối ca và hóa đơn VETC/xăng dầu giúp tiết kiệm tới 32% chi phí.'
      },
      {
        badge: '04 • CHUYỂN GIAO ĐỘI XE',
        title: 'Nhận chuyển giao nhân sự lái xe hoặc triển khai phần mềm đội xe sẵn có',
        desc: 'Chuyển đổi chi phí nhân sự cố định thành chi phí linh hoạt, hoặc triển khai ngay hệ sinh thái phần mềm VnDriveZ trên chính đội xe thuộc sở hữu của Quý công ty.'
      }
    ],

    secCompTag: 'SO SÁNH HIỆU QUẢ CHUYỂN ĐỔI SỐ',
    secCompTitle: 'VnDriveZ khác biệt thế nào so với điều phối truyền thống?',
    secCompSub: 'Thay thế hoàn toàn sổ sách giấy tờ, bảng Excel rời rạc và các cuộc gọi thủ công bằng quy trình tự động hóa thời gian thực.',
    compColTopic: 'Nghiệp vụ vận hành',
    compColVndz: 'Hệ sinh thái VnDriveZ (App & AI)',
    compColTrad: 'Điều phối Truyền thống / Thủ công',
    compRows: [
      {
        topic: 'Bảng Điều phối & Lịch lặp lại',
        vndz: 'Lịch trực quan kiểu Google Calendar (Ngày/Tuần/Tháng/Timeline Xe), tự động lặp lịch T2–T6, bỏ qua ngày lễ Việt–Nhật và khóa cứng chống trùng giờ.',
        trad: 'Ghi bảng trắng hoặc Excel thủ công; nhân viên không thấy khung giờ xe trống nên thường xuyên đặt chồng lịch.'
      },
      {
        topic: 'Chấm công & Đối soát Số Km',
        vndz: 'Check-in/out bằng GPS + Ảnh Selfie S3 + Số Odometer; tự động đối chiếu quãng đường GPS thực tế để ngăn chặn khai khống giờ tăng ca và số Km.',
        trad: 'Tài xế tự ghi phiếu giấy cuối tháng; dễ phát sinh gian lận OT, khó kiểm chứng số Km thực chạy.'
      },
      {
        topic: 'Duyệt Tăng ca (OT) & Chi phí',
        vndz: 'Duyệt 1 chạm trên Web hoặc App Khách hàng kèm ảnh biên lai cầu đường VETC, xăng xe, đỗ xe gắn đúng chuyến đi.',
        trad: 'Nhân sự/Quản lý phải kiểm tra và ký tay từng tờ phiếu giấy, tốn nhiều ngày đối soát cuối tháng.'
      },
      {
        topic: 'Xe & Tài xế Dự phòng (Backup)',
        vndz: 'Cảnh báo sớm bảo dưỡng/nghỉ phép; 1 chạm điều động ngay Xe & Tài xế Dự phòng và tự động gửi thông báo biển số mới tới khách.',
        trad: ' Xoay xở tìm người thay bằng điện thoại vào phút chót, dễ làm lỡ giờ đón Giám đốc hoặc khách sân bay.'
      },
      {
        topic: 'Giao tiếp Đa ngôn ngữ',
        vndz: 'Chat riêng theo từng chuyến đi, dịch tự động tức thì Việt ⇄ Anh ⇄ Nhật kèm gửi ảnh điểm đón và tệp đính kèm S3.',
        trad: 'Gọi điện bất đồng ngôn ngữ giữa chuyên gia Nhật/nước ngoài và tài xế bản địa, dễ nhầm điểm đón.'
      },
      {
        topic: 'Bản đồ Live & Chế độ Đỗ chờ',
        vndz: 'Theo dõi GPS mọi xe trên Điện thoại/PC; bật "Giám sát Đỗ chờ" phát cảnh báo đỏ ngay khi xe tự ý di chuyển >50m hoặc chạy ngoài giờ.',
        trad: 'Mất hoàn toàn tầm nhìn sau khi xe rời công ty hoặc trong lúc tài xế đỗ chờ khách họp/ăn tối.'
      }
    ],

    secTourTag: 'TRẢI NGHIỆM TÍNH NĂNG THỰC TẾ',
    secTourTitle: 'Quản lý toàn trình trên Web & Mobile App — Không cần đào tạo phức tạp',
    secTourSub: 'Chạm vào từng phân hệ bên dưới để xem cách VnDriveZ tự động hóa quy trình hàng ngày.',
    tourTabs: [
      {
        id: 'dispatch',
        badge: 'Google-Calendar Dispatch',
        title: 'Điều phối trực quan & Chia khung giờ xe dùng chung',
        desc: 'Xem toàn cảnh đội xe Full-Width theo Ngày, Tuần, Tháng và Dòng thời gian từng Xe. Hỗ trợ lặp lịch định kỳ thông minh và chia ca xe dùng chung nối tiếp 08:00–09:00, 09:00–10:00.',
        bullets: [
          'Chặn tuyệt đối xếp trùng xe hoặc trùng hành khách trong cùng khung giờ',
          'Tự động bỏ qua lịch nghỉ lễ Việt Nam & Nhật Bản của từng công ty',
          '1 chạm đổi sang Xe/Tài xế Dự phòng (Backup) khi bảo dưỡng'
        ],
        previewMetric: '0 Xung đột lịch • Lặp lịch tự động T2–T6'
      },
      {
        id: 'navigation',
        badge: 'Multi-Stop Smart Nav',
        title: 'Dẫn đường đa điểm nối tiếp & Xếp hạng lộ trình tối ưu',
        desc: 'Khi chuyến đi có nhiều điểm dừng (A → Điểm 1 → Điểm 2 → B), App Tài xế dẫn đường đúng thứ tự, tự động đề xuất 2–3 tuyến xếp theo độ ưu tiên tránh tắc đường, ngập nước và đường hẹp.',
        bullets: [
          'Phát hiện lệch lộ trình tức thì, nhắc quay lại tuyến hoặc tính lại theo đường mới tài xế chọn',
          'Cập nhật tiến độ qua từng chặng thời gian thực cho Khách hàng & Điều phối',
          'Chế độ Giám sát Đỗ chờ (Parked Watch) chống di chuyển xe trái phép'
        ],
        previewMetric: '3 Tuyến tối ưu (Tránh Tắc • Ngập • Đường hẹp)'
      },
      {
        id: 'attendance',
        badge: 'GPS + Selfie + Odometer',
        title: 'Chấm công Selfie S3 & Duyệt OT / Chi phí trong 1 chạm',
        desc: 'Tài xế nhận/trả ca bằng tọa độ GPS, ảnh Selfie thực tế và chỉ số công-tơ-mét. Quản lý hoặc Giám đốc duyệt yêu cầu OT và hóa đơn xăng/cầu đường ngay trên màn hình trong 1 chạm.',
        bullets: [
          'Tự động tách giờ làm chuẩn và hệ số tăng ca ngày thường / cuối tuần / ngày lễ',
          'Lưu trữ toàn bộ ảnh Selfie, bằng lái, đăng kiểm và biên lai trên AWS S3',
          'Cảnh báo tự động nếu độ lệch Km GPS và Odometer vượt ngưỡng 8%'
        ],
        previewMetric: 'Xác thực 3 lớp: GPS • S3 Selfie • Odometer'
      },
      {
        id: 'chat',
        badge: 'Auto-Translated Chat',
        title: 'Gõ tiếng Nhật hoặc Anh — Tài xế nhận ngay tiếng Việt',
        desc: 'Phòng chat bảo mật tách riêng cho từng chuyến đi. Tin nhắn hiển thị song song bản dịch và ngôn ngữ gốc, kèm mẫu câu trả lời nhanh 1 chạm an toàn và gửi ảnh/tài liệu qua S3.',
        bullets: [
          'Dịch hai chiều tự động Thời gian thực: Tiếng Việt ⇄ Tiếng Anh ⇄ Tiếng Nhật',
          'Gửi ảnh cổng đón, vị trí bãi đỗ xe hoặc file lịch trình PDF/Excel trực tiếp',
          'Lưu vết lịch sử số điện thoại cũ & ghi chú liên lạc khi người dùng đổi SĐT'
        ],
        previewMetric: 'Độ trễ < 50ms qua Rust WebSocket Hub'
      }
    ],

    secEcoTag: 'HỆ SINH THÁI 3 ỨNG DỤNG TÁCH BIỆT',
    secEcoTitle: 'Mỗi vai trò một ứng dụng chuyên biệt — Đồng bộ tức thì theo thời gian thực',
    secEcoSub: 'Hệ thống đã sẵn sàng hoạt động trực tiếp. Bạn có thể bấm mở trải nghiệm ngay từng phân hệ dưới đây:',
    ecoApps: [
      {
        variant: 'admin',
        name: 'VnDriveZ Admin',
        roleTag: 'WEB CONSOLE • ĐIỀU PHỐI & QUẢN TRỊ',
        desc: 'Trung tâm chỉ huy dành cho Điều phối viên, Quản trị hệ thống và HCNS Công ty khách thuê: Bảng lịch Google Calendar, Live Fleet Map, 6 phân hệ Master kèm hồ sơ S3, Duyệt OT/Chi phí và Chat tổng đài.',
        ctaPrimary: 'Mở VnDriveZ Admin'
      },
      {
        variant: 'driver',
        name: 'VnDriveZ Driver',
        roleTag: 'IOS • ANDROID APK • WEB TÀI XẾ',
        desc: 'Khoang điều hành dành riêng cho Lái xe: Lịch chạy ưu tiên chuyến hôm nay & đơn mới, dẫn đường đa chặng chống lệch tuyến, Check-in Selfie S3 + Odometer, gửi biên lai chi phí và Chat dịch tự động.',
        ctaPrimary: 'Mở Driver App (Web)',
        ctaApk: 'Tải Android APK'
      },
      {
        variant: 'customer',
        name: 'VnDriveZ Customer',
        roleTag: 'IOS • ANDROID • WEB KHÁCH HÀNG',
        desc: 'Ứng dụng dành cho Giám đốc, Chuyên gia và Nhân viên: Đặt nhanh khung giờ xe dùng chung 08h–17h, đặt xe đón khách VIP sân bay, theo dõi xe & số Km trực tiếp trên Map, khóa Đỗ chờ và duyệt OT 1 chạm.',
        ctaPrimary: 'Mở Customer App (Web)'
      }
    ],

    secScreenTag: 'TIÊU CHUẨN TUYỂN CHỌN & ĐÀO TẠO',
    secScreenTitle: 'Chất lượng tài xế không bao giờ phó mặc cho may rủi',
    secScreenSub: 'Quy trình sàng lọc 5 bước nghiêm ngặt theo tiêu chuẩn phục vụ chuyên gia Nhật Bản & lãnh đạo doanh nghiệp.',
    screenItems: [
      {
        num: '01',
        title: 'Kiểm tra Kỹ năng & Tư duy Không gian',
        desc: 'Sát hạch tay nghề lái xe an toàn, phản xạ xử lý tình huống, khả năng nhận diện lộ trình nội đô và cao tốc.'
      },
      {
        num: '02',
        title: 'Thành thạo Công nghệ & Ứng dụng Số',
        desc: '100% tài xế sử dụng thành thạo VnDriveZ Driver App, bản đồ dẫn đường đa điểm và quy trình báo cáo điện tử.'
      },
      {
        num: '03',
        title: 'Tác phong, Đồng phục & Vệ sinh 5S',
        desc: 'Đồng phục lịch sự, khử khuẩn và vệ sinh khoang xe hàng ngày, thái độ phục vụ đúng mực chuẩn doanh nghiệp Nhật.'
      },
      {
        num: '04',
        title: 'Kiểm tra Sức khỏe & Nồng độ cồn / Chất kích thích',
        desc: 'Khám sức khỏe định kỳ và kiểm tra đột xuất tuyệt đối không cồn/chất kích thích trước khi nhận ca.'
      },
      {
        num: '05',
        title: 'Xác minh Lý lịch & Cam kết Bảo mật (NDA)',
        desc: 'Thẩm tra lý lịch tư pháp rõ ràng và ký cam kết bảo mật tuyệt đối lịch trình di chuyển của Ban Giám đốc.'
      }
    ],

    onboardTitle: 'Triển khai nhanh chóng chỉ trong 5 – 10 ngày làm việc',
    onboardSteps: [
      { step: 'Bước 1', title: 'Khảo sát & Tư vấn', desc: 'Phân tích số lượng xe cố định, xe dùng chung, lộ trình và định mức Km/OT.' },
      { step: 'Bước 2', title: 'Thiết lập Hệ thống & Đội xe', desc: 'Chuẩn bị phương tiện, bảo hiểm, tuyển chọn tài xế và cấu hình Tenant công ty.' },
      { step: 'Bước 3', title: 'Bàn giao 3 Ứng dụng', desc: 'Cấp tài khoản VnDriveZ Admin, Customer App và Driver App đa ngôn ngữ VI/EN/JA.' },
      { step: 'Bước 4', title: 'Vận hành & Tối ưu liên tục', desc: 'Giám sát 24/7, xe dự phòng luôn sẵn sàng và báo cáo đối soát minh bạch hàng tháng.' }
    ],

    secFaqTag: 'CÂU HỎI THƯỜNG GẶP (FAQ)',
    secFaqTitle: 'Giải đáp chi tiết cho Doanh nghiệp',
    faqs: [
      {
        q: 'VnDriveZ có cung cấp trọn gói cả xe ô tô, bảo hiểm và tài xế theo tháng không?',
        a: 'Có. Chúng tôi cung cấp trọn gói xe 4 chỗ (Sedan VIP), 7 chỗ (MPV/SUV) đến 16–45 chỗ kèm bảo hiểm hai chiều, bảo dưỡng định kỳ, xe dự phòng thay thế và tài xế chuyên nghiệp theo hợp đồng tháng/năm hoặc theo chuyến.'
      },
      {
        q: 'Chuyên gia người Nhật / nước ngoài không nói tiếng Việt thì giao tiếp với tài xế bằng cách nào?',
        a: 'Ngay trong ứng dụng VnDriveZ Customer và VnDriveZ Driver đã tích hợp sẵn phòng Chat dịch tự động 3 ngôn ngữ (Nhật ⇄ Việt ⇄ Anh) kèm các nút tin nhắn nhanh 1 chạm và gửi hình ảnh điểm đón, giúp giao tiếp chính xác 100% không cần phiên dịch.'
      },
      {
        q: 'Một xe công ty muốn chia cho nhiều nhân viên cùng đăng ký đi trong ngày có bị trùng lịch không?',
        a: 'Không thể trùng lịch. Chế độ Xe Dùng Chung (Shared Pool) hiển thị rõ các khung giờ trống/đã đặt (ví dụ 08:00–09:00, 09:00–10:00). Hệ thống khóa xung đột thời gian thực ở cấp cơ sở dữ liệu cả cho xe lẫn khách hàng.'
      },
      {
        q: 'Nếu tài xế nghỉ ốm đột xuất hoặc xe chính vào xưởng bảo dưỡng thì xử lý ra sao?',
        a: 'Hệ thống cảnh báo sớm hạn đăng kiểm/bảo dưỡng và hỗ trợ Điều phối viên đổi sang Xe Dự phòng (BACKUP) & Tài xế Dự phòng chỉ bằng 1 chạm; ứng dụng của Khách hàng sẽ tự động cập nhật ngay biển số xe và thông tin tài xế thay thế.'
      },
      {
        q: 'Doanh nghiệp đã có sẵn xe riêng, chỉ muốn thuê tài xế hoặc thuê phần mềm VnDriveZ có được không?',
        a: 'Hoàn toàn được. VnDriveZ cung cấp linh hoạt cả 3 gói: (1) Thuê trọn gói Xe + Tài xế + Phần mềm, (2) Cung ứng & Quản lý đội ngũ Tài xế cho xe sẵn có của công ty, hoặc (3) Triển khai nền tảng phần mềm quản trị đội xe VnDriveZ SaaS / On-Premise.'
      }
    ],

    contactTag: 'LIÊN HỆ & ĐĂNG KÝ DEMO',
    contactTitle: 'Sẵn sàng nâng cấp vận hành đội xe doanh nghiệp của bạn?',
    contactDesc: 'Để lại thông tin để đội ngũ chuyên gia VnDriveZ tư vấn mô hình tối ưu chi phí và cấp tài khoản Demo trải nghiệm thực tế ngay hôm nay.',
    formCompany: 'Tên Công ty / Tổ chức *',
    formCompanyPh: 'VD: Canon Vietnam / Sumitomo Corp...',
    formName: 'Họ tên người liên hệ *',
    formNamePh: 'Nguyễn Văn A / Tanaka Kenji',
    formContact: 'Email hoặc Số điện thoại *',
    formContactPh: 'contact@company.com / 0901 234 567',
    formScale: 'Nhu cầu & Quy mô dự kiến',
    formScaleOpts: [
      'Thuê xe kèm tài xế trọn gói theo tháng (1 – 5 xe)',
      'Thuê đội xe & tài xế quy mô lớn (6 – 30+ xe)',
      'Triển khai Phần mềm Quản trị & Điều phối Đội xe VnDriveZ',
      'Dịch vụ đón tiễn chuyên gia VIP & xe dùng chung khu công nghiệp'
    ],
    formNote: 'Ghi chú yêu cầu thêm',
    formNotePh: 'Khu vực hoạt động (Hà Nội, Hải Phòng, TP.HCM...), thời gian dự kiến...',
    formSubmit: 'Gửi Yêu cầu Tư vấn & Nhận Báo giá',
    formSuccessTitle: 'Đã ghi nhận yêu cầu tư vấn thành công!',
    formSuccessDesc: 'Đội ngũ VnDriveZ sẽ liên hệ với Quý công ty trong vòng 2 giờ làm việc. Bạn cũng có thể bấm trải nghiệm trực tiếp 3 ứng dụng Live Demo ngay bên cạnh.',
    footerCopy: '© 2026 VnDriveZ Mobility Technology. Nền tảng Điều phối & Quản trị Đội xe - Lái xe Doanh nghiệp (VI / EN / JA).'
  },

  en: {
    navServices: 'Services',
    navComparison: 'Why VnDriveZ',
    navProductTour: 'Product Tour',
    navEcosystem: '3-App Ecosystem',
    navScreening: 'Driver Standards',
    navFaq: 'FAQ',
    btnConsoleLogin: 'Dispatch Login',
    btnOpenDashboard: 'Open Console',
    btnGetQuote: 'Get a Quote & Demo',

    heroBadge: 'APP & AI-OPTIMIZED CORPORATE CHAUFFEUR & FLEET DISPATCH',
    heroTitle1: 'Safer, Smarter & More Transparent',
    heroTitleHighlight: 'Corporate Mobility with Technology.',
    heroDesc:
      'End-to-end corporate car-with-driver rental, sequential time-slotted shared fleet scheduling, and multi-stop GPS dispatch built for Japanese, MNC, and Vietnamese enterprises across Hanoi, Hai Phong, Bac Ninh, HCMC, Binh Duong & Da Nang.',
    heroCtaPrimary: 'Request Quote & Consultation',
    heroCtaSecondary: 'Explore the 3 Live Apps',
    heroDownloadApk: 'Download Driver App (.APK)',
    heroStats: [
      { value: '99.8%', label: 'On-time executive pickup rate' },
      { value: 'VI • EN • JA', label: 'Real-time 3-language chat translation' },
      { value: '-32%', label: 'Reduction in fleet & OT overhead' },
      { value: '100%', label: 'Dual GPS & Odometer Km verification' }
    ],

    mockLiveTag: 'LIVE TELEMETRY • HANOI → THANG LONG IP',
    mockVehicleTitle: '30K-888.99 • Toyota Camry 2.5Q (Executive Dedicated)',
    mockDriverSub: 'Chauffeur Nguyen Van Hung • Safety Score 98/100 • S3 Selfie Verified',
    mockKmBadge: '42.6 km GPS • 100% ODO Matched',
    mockParkedBadge: 'Parked Watch: ARMED (<50m)',
    mockChatTitle: 'Auto-Translated Chat (JA ⇄ EN ⇄ VI)',
    mockChatJa: '🇯🇵 CEO Tanaka: Heading down to the lobby in 5 minutes. Main gate please.',
    mockChatVi: '🇻🇳 Auto-translated to Driver: 5 phút nữa tôi xuống sảnh. Đón tại cổng chính nhé.',
    mockSlotsTitle: 'Shared Pool Car 30H-777.55 (Conflict-Free Sequential Time Slots)',

    secServicesTag: 'FOUR REASONS COMPANIES CHOOSE VNDRIVEZ',
    secServicesTitle: 'End-to-end corporate chauffeur & fleet transformation',
    secServicesSub:
      'Combining Japanese-standard hospitality with an enterprise Rust + Nuxt 3 + Flutter DX platform.',
    servicesCards: [
      {
        badge: '01 • END-TO-END',
        title: 'Vehicles, Insurance & Skilled Chauffeurs — One Unified Contract',
        desc: 'Stop juggling separate car rental vendors, driver agencies, and insurance brokers. Procure and manage 4-to-45-seat vehicles, maintenance, compliance, and chauffeurs in one place.'
      },
      {
        badge: '02 • FLEXIBLE TIERS',
        title: '1-on-1 Executive Cars & Sequential Time-Slotted Shared Pool',
        desc: 'Seamlessly run dedicated monthly executive cars alongside shared departmental pool vehicles booked in sequential slots (08:00–09:00, 09:00–10:00) and VIP airport pickups.'
      },
      {
        badge: '03 • DX COST CONTROL',
        title: 'Eliminate Overtime Fraud & Hidden Fuel Waste via App',
        desc: 'GPS + S3 Selfie clock-in/out, dual GPS-vs-Odometer daily kilometer reconciliation, and S3 toll/fuel receipt tracking cut total corporate fleet spend by up to 32%.'
      },
      {
        badge: '04 • DRIVER TRANSFER & SAAS',
        title: 'In-House Driver Transfer or Pure Fleet DX Software Deployment',
        desc: 'Transfer existing company drivers to VnDriveZ to turn fixed labor into flexible cost, or deploy our 3-app platform directly onto your company-owned vehicles.'
      }
    ],

    secCompTag: 'WHY VNDRIVEZ DIFFERS',
    secCompTitle: 'How VnDriveZ outperforms conventional manual dispatch',
    secCompSub: 'We replaced paper timesheets, fragmented spreadsheets, and language-barrier phone calls with real-time apps and smart automation.',
    compColTopic: 'Operation Area',
    compColVndz: 'VnDriveZ Platform (App & Smart DX)',
    compColTrad: 'Conventional / Paper Dispatch',
    compRows: [
      {
        topic: 'Scheduling & Shared Pool',
        vndz: 'Google-Calendar dispatch (Day/Week/Month/Vehicle Timeline), recurring weekday rules skipping holidays, and strict double-booking prevention.',
        trad: 'Manual spreadsheets or phone calls; staff cannot see open slots, causing frequent schedule collisions.'
      },
      {
        topic: 'Attendance & Km Tracking',
        vndz: 'App clock-in/out with GPS, S3 Selfie & start/end Odometer reconciled automatically against real GPS route distance.',
        trad: 'Paper logs tallied at month-end — prone to overtime inflation and unverifiable mileage claims.'
      },
      {
        topic: 'OT & Expense Approval',
        vndz: 'One-tap approval on Web or Customer App with S3-hosted toll/fuel/parking receipt photos linked to each trip.',
        trad: 'Managers manually inspect and sign paper slips one by one at the end of every month.'
      },
      {
        topic: 'Backup Vehicle & Driver',
        vndz: 'Proactive maintenance alerts and 1-tap Backup Vehicle/Driver swap with instant push notification to the passenger.',
        trad: 'Last-minute phone scrambling when a driver is sick or a car breaks down — resulting in missed pickups.'
      },
      {
        topic: 'Multilingual Communication',
        vndz: 'Per-trip private chat with instant Vietnamese ⇄ English ⇄ Japanese auto-translation plus S3 photo/file sharing.',
        trad: 'Stressful phone calls across language barriers leading to pickup misunderstandings.'
      },
      {
        topic: 'Live Map & Parked Watch',
        vndz: 'Every vehicle live on mobile & PC, plus 1-tap Parked Watch alerting instantly if a waiting car moves >50m or runs off-hours.',
        trad: 'Zero visibility once the vehicle leaves the office gate or while waiting outside client venues.'
      }
    ],

    secTourTag: 'INTERACTIVE PRODUCT TOUR',
    secTourTitle: 'Fully managed by Web & Mobile Apps — Intuitive from Day One',
    secTourSub: 'Select each module below to explore how VnDriveZ runs your daily fleet operations.',
    tourTabs: [
      {
        id: 'dispatch',
        badge: 'Google-Calendar Dispatch',
        title: 'Full-Width Calendar & Conflict-Free Shared Vehicle Slots',
        desc: 'Visualize your entire fleet across Day, Week, Month, and Resource Timelines. Configure recurring executive commutes and sequential shared-pool slots effortlessly.',
        bullets: [
          'Database-enforced time-slot exclusivity prevents vehicle & passenger overlaps',
          'Automatically skips Vietnamese & Japanese corporate holidays',
          '1-tap Backup vehicle & chauffeur swap during scheduled maintenance'
        ],
        previewMetric: 'Zero Overlaps • Smart Holiday-Aware Recurrence'
      },
      {
        id: 'navigation',
        badge: 'Multi-Stop Smart Nav',
        title: 'Sequential Multi-Stop Guidance & Hazard-Ranked Routing',
        desc: 'For multi-stop itineraries (A → Stop 1 → Stop 2 → B), VnDriveZ Driver guides each leg in order and ranks 2–3 optimal routes avoiding traffic jams, flooding, and narrow streets.',
        bullets: [
          'Instant off-route detection with return guidance or dynamic re-routing along the driver’s new road',
          'Live stop-by-stop completion updates synced to Customer & Dispatcher screens',
          '1-tap Parked Watch geofence guard against unauthorized vehicle movement'
        ],
        previewMetric: 'Top 3 Ranked Routes (Traffic • Flood • Road Width)'
      },
      {
        id: 'attendance',
        badge: 'GPS + Selfie + Odometer',
        title: 'Selfie-Verified Clock-In & 1-Tap OT / Expense Approval',
        desc: 'Chauffeurs clock in and out with GPS coordinates, an S3-archived selfie, and odometer readings. Managers approve OT and expense receipts in a single tap.',
        bullets: [
          'Automatic regular hours vs. weekday/weekend/holiday overtime calculation',
          'Enterprise AWS S3 storage for avatars, licenses, contracts, selfies & receipts',
          'Automated alert flags whenever GPS distance diverges >8% from odometer delta'
        ],
        previewMetric: 'Triple Verification: GPS • S3 Selfie • Odometer'
      },
      {
        id: 'chat',
        badge: 'Auto-Translated Chat',
        title: 'Type in English or Japanese — Arrives in Vietnamese',
        desc: 'Dedicated chat rooms per trip with automatic trilingual translation, 1-tap polite quick phrases, S3 photo/document attachments, and previous-phone audit tracking.',
        bullets: [
          'Instant 3-way translation: Vietnamese ⇄ English ⇄ Japanese',
          'Share pickup gate photos, parking maps, or PDF itineraries via S3',
          'Preserves previous phone numbers & change notes whenever users update profiles'
        ],
        previewMetric: '< 50ms Latency via Rust Tokio WebSocket Hub'
      }
    ],

    secEcoTag: '3-PRODUCT SEPARATED ECOSYSTEM',
    secEcoTitle: 'Three purpose-built applications — Synchronized in real time',
    secEcoSub: 'All three portals are live right now. Launch and test each role directly:',
    ecoApps: [
      {
        variant: 'admin',
        name: 'VnDriveZ Admin',
        roleTag: 'WEB CONSOLE • DISPATCH & FLEET ADMIN',
        desc: 'Central command portal for Dispatchers, Super Admins, and Client HR/Admin teams: Full-width Google-Calendar Dispatch, Live Fleet Map, 6 S3-backed Master Dossiers, 1-Tap Approvals & Multilingual Chat.',
        ctaPrimary: 'Open VnDriveZ Admin'
      },
      {
        variant: 'driver',
        name: 'VnDriveZ Driver',
        roleTag: 'IOS • ANDROID APK • CHAUFFEUR WEB',
        desc: 'Dedicated Chauffeur Cockpit: Priority Today & New trip queue, multi-stop turn-by-turn navigation with off-route recovery, S3 Selfie + Odometer check-in, receipt upload, and auto-translated chat.',
        ctaPrimary: 'Open Driver App (Web)',
        ctaApk: 'Download Android APK'
      },
      {
        variant: 'customer',
        name: 'VnDriveZ Customer',
        roleTag: 'IOS • ANDROID • PASSENGER WEB',
        desc: 'Executive & Staff Portal: 1-tap shared-pool time-slot booking (07h–17h), VIP airport guest booking, live vehicle & daily Km map tracking, Parked Watch security lock, and 1-tap OT approval.',
        ctaPrimary: 'Open Customer App (Web)'
      }
    ],

    secScreenTag: 'HOW WE SCREEN CHAUFFEURS',
    secScreenTitle: 'Good drivers shouldn’t be left to chance',
    secScreenSub: 'Every chauffeur passes our 5-stage screening and Japanese-standard hospitality training before serving your executives.',
    screenItems: [
      {
        num: '01',
        title: 'Driving & Cognitive Aptitude Assessment',
        desc: 'Practical defensive driving evaluation, spatial awareness, attention testing, and industrial park route mastery.'
      },
      {
        num: '02',
        title: 'Smartphone & Digital App Fluency',
        desc: 'We onboard only chauffeurs who operate VnDriveZ Driver, multi-stop GPS routing, and digital reporting confidently.'
      },
      {
        num: '03',
        title: '5S Cabin Hygiene & Executive Etiquette',
        desc: 'Clean pressed uniforms, daily cabin sanitization, odor-free interiors, and punctual Japanese-standard courtesy.'
      },
      {
        num: '04',
        title: 'Zero-Tolerance Alcohol & Drug Testing',
        desc: 'Pre-employment medical screening plus random surprise checks — zero tolerance for alcohol or substance violations.'
      },
      {
        num: '05',
        title: 'Criminal Background & Confidentiality NDA',
        desc: 'Thorough judicial record verification, employment reference checks, and strict executive itinerary NDA compliance.'
      }
    ],

    onboardTitle: 'Go live in as little as 5 – 10 business days',
    onboardSteps: [
      { step: 'Step 1', title: 'Fleet Consultation', desc: 'Review your dedicated cars, shared-pool slots, routes, and monthly Km/OT quotas.' },
      { step: 'Step 2', title: 'Vehicle & Driver Setup', desc: 'Arrange insured vehicles, screen dedicated chauffeurs, and configure your company tenant.' },
      { step: 'Step 3', title: '3-App Onboarding', desc: 'Issue VnDriveZ Admin, Customer, and Driver accounts in Vietnamese, English & Japanese.' },
      { step: 'Step 4', title: '24/7 Managed Operations', desc: 'Continuous live monitoring, instant backup coverage, and transparent monthly billing.' }
    ],

    secFaqTag: 'FREQUENTLY ASKED QUESTIONS',
    secFaqTitle: 'Answers to common corporate questions',
    faqs: [
      {
        q: 'Can VnDriveZ arrange the vehicles, comprehensive insurance, and chauffeurs together on a monthly contract?',
        a: 'Yes. We provide complete monthly and annual packages covering 4-seat executive sedans, 7-seat MPVs/SUVs, and 16–45 seat shuttles — inclusive of commercial insurance, maintenance, backup vehicles, and trained chauffeurs.'
      },
      {
        q: 'How do Japanese or English-speaking executives communicate with local Vietnamese drivers?',
        a: 'Built-in trilingual auto-translation (Japanese ⇄ English ⇄ Vietnamese) inside VnDriveZ Chat lets passengers type in their native language while drivers read and reply in Vietnamese — complete with 1-tap quick phrases and S3 photo sharing.'
      },
      {
        q: 'Can multiple employees share one company car without double-booking?',
        a: 'Yes. Our Time-Slotted Shared Pool board displays occupied and free 1-hour slots (e.g. 08:00–09:00, 09:00–10:00) in real time and enforces strict conflict locks at the backend level.'
      },
      {
        q: 'What happens if our regular driver is sick or the car needs maintenance?',
        a: 'VnDriveZ tracks compliance and morning readiness in real time. A backup vehicle and spare chauffeur are swapped in 1 tap, and the passenger automatically receives updated vehicle and driver details.'
      },
      {
        q: 'We already own company cars — can we hire drivers only or license the VnDriveZ software?',
        a: 'Absolutely. Choose full Car + Driver rental, Chauffeur Dispatch / Driver Transfer for your existing cars, or standalone VnDriveZ SaaS / On-Premise software licensing.'
      }
    ],

    contactTag: 'LET’S TALK',
    contactTitle: 'Ready to modernize your corporate fleet & driver dispatch?',
    contactDesc: 'Request a tailored cost-saving proposal or an instant walkthrough of the VnDriveZ ecosystem.',
    formCompany: 'Company / Organization *',
    formCompanyPh: 'e.g. Canon Vietnam / Sumitomo Corp...',
    formName: 'Your Name *',
    formNamePh: 'Kenji Tanaka / Nguyen Van A',
    formContact: 'Work Email or Phone *',
    formContactPh: 'name@company.com / +84 901 234 567',
    formScale: 'Service Model & Fleet Scale',
    formScaleOpts: [
      'Monthly Car + Chauffeur Rental (1 – 5 vehicles)',
      'Enterprise Fleet & Chauffeur Outsourcing (6 – 30+ vehicles)',
      'VnDriveZ Fleet & Dispatch Software Licensing (SaaS / On-Prem)',
      'VIP Airport Transfers & Industrial Park Shared Shuttles'
    ],
    formNote: 'Additional Notes',
    formNotePh: 'Operating cities (Hanoi, Hai Phong, HCMC...), target start date...',
    formSubmit: 'Request Proposal & Live Demo',
    formSuccessTitle: 'Thank you! Your inquiry has been received.',
    formSuccessDesc: 'Our VnDriveZ enterprise mobility team will reach out within 2 business hours. You can also test all 3 live applications right away.',
    footerCopy: '© 2026 VnDriveZ Mobility Technology. Enterprise Chauffeur & Fleet Dispatch Platform (VI / EN / JA).'
  },

  ja: {
    navServices: 'サービス特徴',
    navComparison: '従来との比較',
    navProductTour: 'アプリ機能紹介',
    navEcosystem: '3つの専用アプリ',
    navScreening: '採用・安全基準',
    navFaq: 'よくある質問',
    btnConsoleLogin: '管理画面ログイン',
    btnOpenDashboard: '配車管理画面へ',
    btnGetQuote: '資料請求・お問い合わせ',

    heroBadge: 'アプリ＆AIで最適化する法人向け運転手派遣・社用車運行管理',
    heroTitle1: 'テクノロジーで、もっと安全・便利・透明な',
    heroTitleHighlight: '次世代コーポレート配車・車両管理。',
    heroDesc:
      'ハノイ・ハイフォン・バクニン・ホーチミン・ビンズン・ダナンの日系・外資系・大手企業様へ。専属役員車（車両＋運転手パッケージ）、社員間の時間枠シェア配車、複数経由地ナビ、日⇄越⇄英リアルタイム自動翻訳チャットを一元提供します。',
    heroCtaPrimary: '無料お見積り・デモ相談',
    heroCtaSecondary: '3つのライブアプリを体験',
    heroDownloadApk: 'ドライバー用APKをダウンロード',
    heroStats: [
      { value: '99.8%', label: '定刻お迎え遵守率' },
      { value: '日・英・越', label: '3言語リアルタイム自動翻訳チャット' },
      { value: '-32%', label: '運行管理コスト・不正残業の削減' },
      { value: '100%', label: 'GPS距離×オドメーター二重照合' }
    ],

    mockLiveTag: 'リアルタイム運行中 • ハノイ → タンロン工業団地',
    mockVehicleTitle: '30K-888.99 • Toyota Camry 2.5Q（社長専属固定車）',
    mockDriverSub: 'フン運転手 • 安全スコア 98/100 • S3セルフィー出勤認証済',
    mockKmBadge: 'GPS 42.6 km • メーター完全一致',
    mockParkedBadge: '駐車監視モード: ON (<50m)',
    mockChatTitle: '日本語 ⇄ ベトナム語 自動翻訳チャット',
    mockChatJa: '🇯🇵 田中社長: あと5分でロビーに降ります。正面玄関にお願いします。',
    mockChatVi: '🇻🇳 運転手への自動翻訳: 5 phút nữa tôi xuống sảnh. Vui lòng đón tại cổng chính nhé.',
    mockSlotsTitle: '時間枠共用車 30H-777.55（重複ゼロの順次タイムスロット予約）',

    secServicesTag: 'VNDRIVEZが選ばれる4つの理由',
    secServicesTitle: '日系企業の社用車・ドライバー課題をワンストップで解決',
    secServicesSub: '日本品質のきめ細かな運行管理と、Rust・Nuxt 3・Flutterによる最新DX基盤を融合。',
    servicesCards: [
      {
        badge: '01 • ワンストップ契約',
        title: '車両調達・任意保険・優秀な運転手まで一括管理',
        desc: 'レンタカー会社、人材派遣会社、保険会社と個別にやり取りする必要はありません。4人乗りVIPセダンから45人乗りバスまで、点検・保険・配車を一元管理します。'
      },
      {
        badge: '02 • 多彩な利用形態',
        title: '役員専属固定車（1対1）＆ 社員向け時間枠シェア車両',
        desc: '社長・駐在員向けの月極専属車はもちろん、1台の社用車を複数社員で「08:00–09:00」「09:00–10:00」と順次予約する時間枠共用や空港VIP送迎にも柔軟に対応。'
      },
      {
        badge: '03 • 圧倒的なDXコスト削減',
        title: 'GPS＋セルフィー打刻＆メーター照合で不正残業を防止',
        desc: 'AWS S3保存の顔写真付き出退勤打刻、GPS走行距離とオドメーターの自動突合、VETC通行料・給油領収書の紐付け管理で無駄なコストを徹底排除します。'
      },
      {
        badge: '04 • 転籍＆システム導入',
        title: '自社ドライバーの転籍受入・自社所有車へのDXシステム導入',
        desc: '現在雇用中のドライバー転籍による固定費の変動費化や、貴社保有車両へのVnDriveZフリート管理システム単体導入も可能です。'
      }
    ],

    secCompTag: '従来型運行管理との違い',
    secCompTitle: '紙や電話に頼るアナログ配車を、アプリとAIで完全刷新',
    secCompSub: '日報の手書き集計や言葉の壁によるストレスをなくし、透明でスピーディな運行体制を構築します。',
    compColTopic: '管理項目',
    compColVndz: 'VnDriveZ（アプリ＆スマートDX）',
    compColTrad: '従来のアナログ派遣・手書き管理',
    compRows: [
      {
        topic: '配車カレンダー・共用予約',
        vndz: 'Googleカレンダー形式（日/週/月/車両タイムライン）、越・日祝日を自動除外する定期繰り返し、重複予約ブロック機能を搭載。',
        trad: 'Excelや電話での手配。空き時間が見えずダブルブッキングや手配漏れが頻発。'
      },
      {
        topic: '勤怠・走行距離（Km）管理',
        vndz: 'アプリでGPS＋S3セルフィー打刻＋始業/終業メーター記録。実GPS距離と自動照合し水増し請求を防止。',
        trad: '月末の紙日報による自己申告。残業代や私的走行のチェックが困難。'
      },
      {
        topic: '残業・経費のワンタップ承認',
        vndz: '管理画面や乗客アプリから写真・VETC領収書付き申請をワンタップで承認・差戻し。',
        trad: '担当者が紙の伝票を1枚ずつ目視確認・押印し、月末の精算業務が肥大化。'
      },
      {
        topic: 'バックアップ配車体制',
        vndz: '車検・点検アラートや急な欠勤時も、ワンタップで予備車両・予備ドライバーへ切替し乗客へ自動通知。',
        trad: '当日の電話連絡で代替手配に奔走し、お迎え遅延が発生。'
      },
      {
        topic: '多言語チャット連絡',
        vndz: '日本語で入力すればベトナム語へ自動翻訳。S3画像・PDF共有や定型スタンプでベトナム語不要。',
        trad: '言葉が通じない電話連絡で、待ち合わせ場所の行き違いが発生。'
      },
      {
        topic: 'ライブ地図＆駐車監視',
        vndz: '全車両をPC・スマホ地図でリアルタイム把握。待機中の無断移動（50m超）や時間外走行を即座に警告。',
        trad: '出発後や会食・ゴルフ待機中の車両位置・私的利用が全く見えない。'
      }
    ],

    secTourTag: 'プロダクトツアー',
    secTourTitle: '特別な研修は不要 — 見たまま直感的に使えるWeb＆モバイル画面',
    secTourSub: '以下のタブを切り替えて、VnDriveZの主要機能をご確認ください。',
    tourTabs: [
      {
        id: 'dispatch',
        badge: 'Googleカレンダー型配車',
        title: 'フルワイド配車カレンダー＆時間枠シェアリング',
        desc: '日・週・月・車両別タイムラインを横スクロールなしで一覧表示。役員の平日定期送迎から社員の時間枠共用車予約までスマートに管理できます。',
        bullets: [
          '車両・乗客の時間重複をデータベースレベルで自動ブロック',
          'ベトナム祝日および日系企業独自の休日カレンダーを自動スキップ',
          '点検・急病時もワンタップで予備車（BACKUP）へ即時振替'
        ],
        previewMetric: '重複ゼロ • 祝日自動除外の定期スケジュール'
      },
      {
        id: 'navigation',
        badge: '複数経由地スマートナビ',
        title: '順序通りの経由地案内＆渋滞・冠水回避ルート提案',
        desc: '複数立ち寄り先（A → 経由1 → 経由2 → B）を順番通りにナビゲート。渋滞・冠水エリア・狭路を考慮した優先2〜3ルートを自動提案します。',
        bullets: [
          'ルート逸脱時は即座に警告し、復帰ルートまたは現在道路での再案内を提示',
          '各経由地の通過状況を乗客アプリ・管理画面へリアルタイム同期',
          '待機中の無断移動を検知する駐車監視（Parked Watch）機能'
        ],
        previewMetric: '優先度順3ルート提案（渋滞・冠水・狭路回避）'
      },
      {
        id: 'attendance',
        badge: 'GPS＋セルフィー＋メーター',
        title: 'セルフィー付き出退勤打刻＆ワンタップ残業・経費承認',
        desc: 'ドライバーはGPS位置・本人セルフィー画像（S3保存）・メーター数値で出退勤。管理者は一覧画面からワンタップで残業や領収書を承認できます。',
        bullets: [
          '所定労働時間と平日・週末・祝日残業時間を自動集計',
          '顔写真・免許証・車検証・領収書ファイルをAWS S3で安全に一元保管',
          'GPS距離とメーター差分の乖離（8%超）を自動検知しアラート表示'
        ],
        previewMetric: '3重チェック: GPS位置 • S3顔写真 • メーター値'
      },
      {
        id: 'chat',
        badge: '3言語自動翻訳チャット',
        title: '日本語で送信、ドライバーにはベトナム語で届く',
        desc: '運行ごとの専用チャットルームで日本語⇄ベトナム語⇄英語を瞬時に自動翻訳。ワンタップ定型文やS3画像・書類送信、電話番号変更履歴の追跡にも対応。',
        bullets: [
          '日本語・英語・ベトナム語のリアルタイム双方向自動翻訳',
          '乗車ゲート写真やPDFスケジュール表をS3経由でそのまま共有',
          'プロフィール更新時に旧電話番号と変更メモを自動履歴保存'
        ],
        previewMetric: 'Rust WebSocket基盤による50ms未満の高速同期'
      }
    ],

    secEcoTag: '役割別に分離された3つの専用プロダクト',
    secEcoTitle: '管理者・ドライバー・お客様それぞれに最適化された専用アプリ',
    secEcoSub: 'すべてのアプリが現在稼働中です。ワンクリックで実際の画面をお試しいただけます：',
    ecoApps: [
      {
        variant: 'admin',
        name: 'VnDriveZ Admin',
        roleTag: 'WEB管理コンソール • 配車＆フリート統括',
        desc: '配車担当者・総務管理者向けWebポータル：フルワイド配車カレンダー、ライブGPSマップ、S3書類対応の6種マスター管理、ワンタップ承認センター、多言語チャットを統合。',
        ctaPrimary: 'VnDriveZ Admin を開く'
      },
      {
        variant: 'driver',
        name: 'VnDriveZ Driver',
        roleTag: 'IOS • ANDROID APK • ドライバー専用アプリ',
        desc: 'プロドライバー専用コックピット：本日＆新着優先スケジュール、複数経由地ナビ＆ルート逸脱復帰、S3セルフィー＋メーター打刻、経費領収書送信、自動翻訳チャット。',
        ctaPrimary: 'Driver App (Web版) を開く',
        ctaApk: 'Android APK をダウンロード'
      },
      {
        variant: 'customer',
        name: 'VnDriveZ Customer',
        roleTag: 'IOS • ANDROID • お客様・駐在員専用アプリ',
        desc: '役員・社員様向けポータル：共用車の空き時間枠ワンタップ予約、空港VIP来賓手配、リアルタイム車両位置＆日次走行Km確認、駐車監視ロック、残業ワンタップ承認。',
        ctaPrimary: 'Customer App (Web版) を開く'
      }
    ],

    secScreenTag: '厳選されたドライバー採用基準',
    secScreenTitle: '優秀なドライバーを「運任せ」にしない5段階審査',
    secScreenSub: '日系企業の役員・駐在員様に安心してご乗車いただくため、厳格な採用・衛生・コンプライアンス基準を徹底しています。',
    screenItems: [
      {
        num: '01',
        title: '運転適性・空間認知テスト',
        desc: '安全運転技能、注意力、判断力および主要工業団地・都市部ルートの熟知度を事前に厳格審査。'
      },
      {
        num: '02',
        title: 'デジタル・スマートアプリ操作力',
        desc: 'VnDriveZ Driverアプリ、複数経由地ナビ、デジタル日報・写真報告を確実に使いこなせる人材のみを採用。'
      },
      {
        num: '03',
        title: '5S衛生管理・ビジネスマナー',
        desc: '清潔な制服着用、毎日の車内除菌・消臭清掃、時間厳守と礼儀正しい日本基準の接遇マナーを徹底。'
      },
      {
        num: '04',
        title: 'アルコール・薬物検査の徹底',
        desc: '採用時の健康診断に加え、日常の点呼および抜き打ち検査を実施。違反者は即時交代・厳正対処します。'
      },
      {
        num: '05',
        title: '身元調査・機密保持契約（NDA）',
        desc: '犯罪歴・職歴の厳格なバックグラウンドチェックと、役員移動スケジュールに関する秘密保持契約を締結。'
      }
    ],

    onboardTitle: 'お申し込みから最短5〜10営業日でスピーディに導入開始',
    onboardSteps: [
      { step: 'STEP 1', title: 'ヒアリング・ご提案', desc: '専属車・共用車の台数、運行ルート、月間走行距離・残業規定を確認。' },
      { step: 'STEP 2', title: '車両・ドライバー手配', desc: '保険付き車両の準備、専任ドライバー選考、貴社専用テナント環境を構築。' },
      { step: 'STEP 3', title: '3アプリのアカウント発行', desc: '日・英・越対応のAdmin・Customer・Driverアカウントを即日共有。' },
      { step: 'STEP 4', title: '運行開始・24時間サポート', desc: 'リアルタイム運行監視、バックアップ車待機、月次透明レポートを提供。' }
    ],

    secFaqTag: 'よくあるご質問（FAQ）',
    secFaqTitle: '導入前のよくあるご質問',
    faqs: [
      {
        q: '運転手だけでなく、車両や自動車保険もセットで月極契約できますか？',
        a: 'はい、可能です。VIPセダン、7人乗りMPV/SUV、通勤バスまで、車両・任意保険・定期点検・代車保証・専任ドライバーをすべて含めた月極パッケージでご契約いただけます。'
      },
      {
        q: 'ベトナム語が話せなくてもドライバーとスムーズに連絡できますか？',
        a: 'アプリ内のチャットに「日本語 ⇄ ベトナム語 ⇄ 英語」自動翻訳機能を搭載しています。日本語で入力するだけでドライバー側に自然なベトナム語で届き、ワンタップ定型文や写真送信も可能です。'
      },
      {
        q: '1台の社用車を複数の社員で時間帯を分けて予約・共用できますか？',
        a: 'はい。「08:00–09:00：A様」「09:00–10:00：B様」のように空き時間枠を視覚的に確認してワンタップ予約でき、重複予約はシステムが自動ブロックします。'
      },
      {
        q: '担当ドライバーの急な体調不良や車両点検の日はどうなりますか？',
        a: '管理システムがリアルタイムに稼働状況を監視しており、予備車両（BACKUP）および予備ドライバーをワンタップで即時手配し、お客様のアプリへ新しい車両番号を自動通知します。'
      },
      {
        q: 'すでに自社所有の社用車がある場合、運転手派遣のみ・システムのみの導入も可能ですか？',
        a: 'はい、貴社所有車へのドライバー派遣・転籍プランや、VnDriveZ運行管理ソフトウェア（SaaS／オンプレミス）単体でのご導入にも柔軟に対応しております。'
      }
    ],

    contactTag: 'お問い合わせ・デモ予約',
    contactTitle: '貴社の社用車・ドライバー運行管理を最適化しませんか？',
    contactDesc: '料金プランのお見積りや、実際のアプリ画面を使ったオンラインデモをお気軽にお申し込みください。',
    formCompany: '貴社名 *',
    formCompanyPh: '例：Canon Vietnam / 住友商事ベトナム...',
    formName: 'ご担当者様氏名 *',
    formNamePh: '田中 健二 / Nguyen Van A',
    formContact: 'メールアドレス または 電話番号 *',
    formContactPh: 'tanaka@company.co.jp / 0901 234 567',
    formScale: 'ご希望のプラン・台数規模',
    formScaleOpts: [
      '車両＋専属ドライバー 月極パッケージ（1〜5台）',
      '法人フリート一括アウトソーシング（6〜30台以上）',
      'VnDriveZ 配車・車両管理システム導入（SaaS / 自社車両向け）',
      '空港VIP送迎・工業団地シャトル / 時間枠シェア配車'
    ],
    formNote: 'ご要望・ご質問など',
    formNotePh: 'ご利用エリア（ハノイ、ハイフォン、ホーチミン等）、導入希望時期など...',
    formSubmit: '無料お見積り・デモを申し込む',
    formSuccessTitle: 'お問い合わせを受け付けました！',
    formSuccessDesc: '担当者より2営業時間以内にご連絡いたします。右側のリンクから3つのライブデモアプリも今すぐお試しいただけます。',
    footerCopy: '© 2026 VnDriveZ Mobility Technology. 法人向け運転手派遣・社用車DXプラットフォーム (VI / EN / JA).'
  }
}
