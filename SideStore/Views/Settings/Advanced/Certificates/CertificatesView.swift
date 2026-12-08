
//
//  CertificatesView.swift
//  SideStore
//

import SwiftUI
import UIKit
import SideSign
import UniformTypeIdentifiers

private enum CertCSSTheme {
    static var savedColorScheme: ColorScheme? {
        switch UserDefaults.standard.integer(forKey: "com.sidestore.settings.appearanceMode") {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }

    static let white = Color.white
    static let cardBackground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
            : UIColor.white
    })
    static let floatingPillBg = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 0.95)
            : UIColor.white.withAlphaComponent(0.95)
    })
    static let heroPillBg = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 0.92)
            : UIColor.white
    })
    static let pureBlack = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 243/255, green: 246/255, blue: 252/255, alpha: 1.0)
            : UIColor(red: 15/255, green: 20/255, blue: 32/255, alpha: 1.0)
    })
    static let subText = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 175/255, green: 186/255, blue: 210/255, alpha: 1.0)
            : UIColor(red: 82/255, green: 92/255, blue: 112/255, alpha: 1.0)
    })
    static let light = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 42/255, blue: 62/255, alpha: 1.0)
            : UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    })
    static let border = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.11)
            : UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    })
    static let innerBorder = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.09)
            : UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    })
    static let blue = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0)
    })
    static let heroBlue = blue
    static let purple = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 162/255, green: 120/255, blue: 248/255, alpha: 1.0)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    })
    static let green = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 56/255, green: 212/255, blue: 96/255, alpha: 1.0)
            : UIColor(red: 36/255, green: 162/255, blue: 68/255, alpha: 1.0)
    })
    static let magenta = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
            : UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0)
    })
    static let dark = pureBlack

    static let bgGradientStart = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 243/255, green: 226/255, blue: 255/255, alpha: 1.0)
    })
    static let bgGradientEnd = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 12/255, green: 23/255, blue: 38/255, alpha: 1.0)
            : UIColor(red: 224/255, green: 246/255, blue: 255/255, alpha: 1.0)
    })

    static var bgGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [bgGradientStart, bgGradientEnd]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static let cardShadow = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.32)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.09)
    })

    static let heroGradient = LinearGradient(
        gradient: Gradient(colors: [
            Color(UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 22/255, green: 106/255, blue: 228/255, alpha: 0.92)
                    : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95)
            }),
            Color(UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor(red: 98/255, green: 54/255, blue: 184/255, alpha: 0.90)
                    : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92)
            })
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static var accentUnderlineGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [blue, purple]),
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
}

private struct ClearListBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, tvOS 16.0, *) {
            content.scrollContentBackground(.hidden)
        } else {
            content.onAppear {
                UITableView.appearance().backgroundColor = .clear
            }
        }
    }
}

struct CertificatesView: View {
    weak var presentingViewController: UIViewController?
    
    @StateObject private var viewModel = CertificatesViewModel()
    
    private var allowedImportTypes: [UTType] {
        ["p12", "pfx", "pkcs12", "der", "cer", "crt", "pem"].compactMap { UTType(filenameExtension: $0) }
    }
    private var allowedKeyImportTypes: [UTType] {
        ["key", "pem", "der"].compactMap { UTType(filenameExtension: $0) }
    }
    
    @State private var showCreateSheet            = false
    @State private var showFileImporter           = false
    @State private var showRevokeConfirmation     = false
    @State private var showDeactivateConfirmation = false
    @State private var showDeleteConfirmation     = false
    @State private var showExportPasswordPrompt   = false
    @State private var showClearKeyConfirmation   = false
    @State private var hasInitialLoaded           = false
    @State private var hasCopiedActiveSerial      = false
    
    @State private var exportPasswordInput   = ""
    @State private var fileImportMode: FileImportMode       = .certificate
    @State private var keyTextImportItem: KeyTextImportItem? = nil
    @State private var privateKeyTextInput   = ""
    
    @State private var deleteLocalOnRevoke: Bool = true
    
    @State private var certificateToRevoke:      ALTX509Certificate? = nil
    @State private var certificateToDelete:      ALTX509Certificate? = nil
    @State private var certificateToExport:      ALTX509Certificate? = nil
    @State private var certificateToAddKeyFor:   ALTX509Certificate? = nil
    @State private var certificateToClearKeyFor: ALTX509Certificate? = nil
    
    var body: some View {
        ZStack(alignment: .top) {
            CertCSSTheme.bgGradient
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                topFloatingActionToolbar
                
                List {
                    Section {
                        heroBannerSection
                            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                            .listRowBackground(Color.clear)
                            #if !os(tvOS)
                            .listRowSeparator(.hidden)
                            #endif
                    }
                    
                    ActiveCertSectionView(
                        viewModel: viewModel,
                        hasCopiedActiveSerial: $hasCopiedActiveSerial,
                        onDeactivate: { showDeactivateConfirmation = true }
                    )
                    .foregroundColor(CertCSSTheme.pureBlack)
                    .listRowBackground(CertCSSTheme.cardBackground)
                    
                    CertificatesListView(
                        viewModel: viewModel,
                        onRowTap:     { pushDetailView(for: $0) },
                        onRevoke:     { presentRevokeAlert(for: $0) },
                        onExportP12:  { cert in
                            certificateToExport = cert
                            exportPasswordInput = ""
                            showExportPasswordPrompt = true
                        },
                        onClearKey:   { cert in
                            certificateToClearKeyFor = cert
                            showClearKeyConfirmation = true
                        },
                        onAddKeyBin:  { cert in
                            importPrivateKeyAction(for: cert)
                        },
                        onAddKeyText: { cert in
                            keyTextImportItem = KeyTextImportItem(id: cert.serialNumber, cert: cert)
                        },
                        onDelete: { certificateToDelete = $0; showDeleteConfirmation = true }
                    )
                    .foregroundColor(CertCSSTheme.pureBlack)
                    .listRowBackground(CertCSSTheme.cardBackground)
                }
                #if !os(tvOS)
                .listStyle(.insetGrouped)
                #endif
                .modifier(ClearListBackgroundModifier())
                .refreshable {
                    await withCheckedContinuation { continuation in
                        viewModel.loadCertificates(presentingViewController: presentingViewController, isPullToRefresh: true) {
                            continuation.resume()
                        }
                    }
                }
            }
            
            if viewModel.isLoading { LoadingOverlay() }
        }
        .navigationTitle("Chứng chỉ")
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                SwiftUI.Button {
                    viewModel.isGlobalHideActive.toggle()
                } label: {
                    Image(systemName: viewModel.isGlobalHideActive ? "eye.slash" : "eye")
                        .foregroundColor(CertCSSTheme.blue)
                }
                .accessibilityLabel("Ẩn/Hiện thông tin nhạy cảm")
                
                SwiftUI.Button {
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundColor(viewModel.team == nil ? Color.gray : CertCSSTheme.blue)
                }
                .accessibilityLabel("Tạo chứng chỉ")
                .disabled(viewModel.team == nil)
                
                SwiftUI.Button {
                    importCertificatesAction()
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .foregroundColor(CertCSSTheme.purple)
                }
                .accessibilityLabel("Nhập chứng chỉ")
            }
        }
        .onAppear {
            guard !hasInitialLoaded else { return }
            hasInitialLoaded = true
            viewModel.loadCertificates(presentingViewController: nil)
        }
        .alert("Đã xảy ra lỗi", isPresented: $viewModel.showErrorAlert) {
            SwiftUI.Button("Đóng", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "Đã xảy ra lỗi không xác định.")
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateCertificateSheetView(
                viewModel: viewModel,
                presentingViewController: presentingViewController,
                isPresented: $showCreateSheet
            )
            .preferredColorScheme(CertCSSTheme.savedColorScheme)
        }
        .alert("Hủy kích hoạt chứng chỉ", isPresented: $showDeactivateConfirmation) {
            SwiftUI.Button("Hủy kích hoạt", role: .destructive) { viewModel.deactivateActiveCertificate() }
            SwiftUI.Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bạn có chắc chắn muốn hủy kích hoạt chứng chỉ ký ứng dụng đang dùng trên thiết bị này không?")
        }
        .alert("Xóa chứng chỉ", isPresented: $showDeleteConfirmation) {
            SwiftUI.Button("Xóa", role: .destructive) {
                if let cert = certificateToDelete { viewModel.deleteCertificate(cert) }
            }
            SwiftUI.Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bạn có chắc chắn muốn xóa chứng chỉ này khỏi bộ nhớ cục bộ của thiết bị không?")
        }
        .alert("Mật khẩu giải mã chứng chỉ", isPresented: $viewModel.showPasswordPromptForImport) {
            SecureField("Nhập mật khẩu...", text: $viewModel.importPasswordInput)
            SwiftUI.Button("Nhập") { viewModel.submitImportPassword() }
            SwiftUI.Button("Hủy", role: .cancel) { viewModel.cancelImport() }
        } message: {
            Text("Vui lòng nhập mật khẩu để giải mã tệp chứng chỉ.\n\nTệp: \(viewModel.currentImportFilename)")
        }
        .alert("Thành công", isPresented: $viewModel.showAlert) {
            SwiftUI.Button("OK", role: .cancel) { viewModel.alertMessage = nil }
        } message: {
            Text(viewModel.alertMessage ?? "")
        }
        .alert("Kết quả nhập chứng chỉ", isPresented: $viewModel.showImportSummary) {
            if viewModel.importFailedCount > 0 {
                SwiftUI.Button("Xem chi tiết lỗi") {
                    DispatchQueue.main.async {
                        viewModel.showFailuresAlert = true
                    }
                }
                SwiftUI.Button("Đóng", role: .cancel) {}
            } else {
                SwiftUI.Button("OK", role: .cancel) {}
            }
        } message: {
            Text(viewModel.importSummaryMessage)
        }
        .sheet(isPresented: $viewModel.showFailuresAlert) {
            NavigationView {
                ZStack {
                    CertCSSTheme.bgGradient.ignoresSafeArea()
                    List {
                        ForEach(viewModel.failedImportsList, id: \.self) { failure in
                            Text(failure)
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(CertCSSTheme.magenta)
                                .padding(.vertical, 6)
                                .listRowBackground(CertCSSTheme.cardBackground)
                        }
                    }
                    .modifier(ClearListBackgroundModifier())
                }
                .navigationTitle("Danh sách lỗi khi nhập")
                #if !os(tvOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        SwiftUI.Button("Xong") {
                            viewModel.showFailuresAlert = false
                        }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(CertCSSTheme.blue)
                    }
                }
            }
            .preferredColorScheme(CertCSSTheme.savedColorScheme)
        }
        .alert("Đặt mật khẩu xuất chứng chỉ", isPresented: $showExportPasswordPrompt) {
            SecureField("Nhập mật khẩu bảo vệ...", text: $exportPasswordInput)
            SwiftUI.Button("Xuất (.p12)") {
                if let cert = certificateToExport, let signable = viewModel.getSignableCertificate(for: cert.serialNumber) {
                    CertificateExporter.shareP12(signable, password: exportPasswordInput, onShare: { viewModel.shareURL = $0 }) { viewModel.errorMessage = $0 }
                }
            }
            SwiftUI.Button("Hủy", role: .cancel) {}
        } message: {
            Text("Thiết lập mật khẩu để mã hóa và bảo vệ tệp chứng chỉ .p12 khi xuất ra ngoài.")
        }
        .alert("Xóa khóa riêng tư (Private Key)", isPresented: $showClearKeyConfirmation) {
            if let cert = certificateToClearKeyFor {
                SwiftUI.Button("Xóa khóa", role: .destructive) {
                    viewModel.clearPrivateKey(for: cert)
                    certificateToClearKeyFor = nil
                }
            }
            SwiftUI.Button("Hủy", role: .cancel) { certificateToClearKeyFor = nil }
        } message: {
            if let cert = certificateToClearKeyFor {
                Text("Thao tác này sẽ xóa khóa riêng tư (Private Key) đang lưu trên máy của chứng chỉ này.\n\nTên: \(cert.name)\nSố Sê-ri: \(cert.serialNumber)")
            }
        }
        #if !os(tvOS)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: fileImportMode == .certificate ? allowedImportTypes : allowedKeyImportTypes,
            allowsMultipleSelection: fileImportMode == .certificate
        ) { result in
            switch result {
            case .success(let urls):
                switch fileImportMode {
                case .certificate:
                    viewModel.startBulkImport(urls: urls)
                case .privateKey:
                    if let url = urls.first, let cert = certificateToAddKeyFor {
                        _ = url.startAccessingSecurityScopedResource()
                        defer { url.stopAccessingSecurityScopedResource() }
                        do {
                            viewModel.importPrivateKey(data: try Data(contentsOf: url), for: cert)
                        } catch {
                            viewModel.errorMessage = "Không thể đọc tệp khóa riêng tư: " + error.localizedDescription
                        }
                    }
                }
            case .failure(let error):
                let type = fileImportMode == .certificate ? "tệp chứng chỉ" : "khóa riêng tư"
                viewModel.errorMessage = "Không thể chọn \(type): " + error.localizedDescription
            }
        }
        #endif
        .sheet(item: $keyTextImportItem) { item in
            PrivateKeyTextInputView(
                text: $privateKeyTextInput,
                cert: item.cert,
                viewModel: viewModel,
                allowedKeyImportTypes: allowedKeyImportTypes,
                onCancel: {
                    keyTextImportItem = nil
                    privateKeyTextInput = ""
                }
            )
            .preferredColorScheme(CertCSSTheme.savedColorScheme)
        }
        .sheet(isPresented: Binding<Bool>(
            get: { viewModel.shareURL != nil },
            set: { if !$0 { viewModel.shareURL = nil } }
        )) {
            if let url = viewModel.shareURL {
                ActivityViewController(activityItems: [url])
            }
        }
    }
    
    private var topFloatingActionToolbar: some View {
        HStack(spacing: 10) {
            Spacer()
                .frame(width: 54)
            
            Spacer()
            
            SwiftUI.Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.isGlobalHideActive.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: viewModel.isGlobalHideActive ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(viewModel.isGlobalHideActive ? "Đang ẩn" : "Hiển thị")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundColor(viewModel.isGlobalHideActive ? CertCSSTheme.purple : CertCSSTheme.blue)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(CertCSSTheme.floatingPillBg)
                .cornerRadius(17)
                .overlay(
                    RoundedRectangle(cornerRadius: 17)
                        .stroke(CertCSSTheme.border, lineWidth: 1)
                )
                .shadow(color: CertCSSTheme.cardShadow, radius: 6, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            
            SwiftUI.Button {
                showCreateSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(viewModel.team == nil ? Color.gray.opacity(0.5) : CertCSSTheme.blue)
                    .frame(width: 34, height: 34)
                    .background(CertCSSTheme.floatingPillBg)
                    .cornerRadius(17)
                    .overlay(
                        RoundedRectangle(cornerRadius: 17)
                            .stroke(CertCSSTheme.border, lineWidth: 1)
                    )
                    .shadow(color: CertCSSTheme.cardShadow, radius: 6, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.team == nil)
            
            SwiftUI.Button {
                importCertificatesAction()
            } label: {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(CertCSSTheme.purple)
                    .frame(width: 34, height: 34)
                    .background(CertCSSTheme.floatingPillBg)
                    .cornerRadius(17)
                    .overlay(
                        RoundedRectangle(cornerRadius: 17)
                            .stroke(CertCSSTheme.border, lineWidth: 1)
                    )
                    .shadow(color: CertCSSTheme.cardShadow, radius: 6, x: 0, y: 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 6)
    }
    
    private var heroBannerSection: some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 120, height: 120)
                .offset(x: 35, y: -45)
            
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 30, height: 30)
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                    }
                    
                    Text("Quản Lý Chứng Chỉ")
                        .font(.system(size: 22.5, weight: .heavy, design: .rounded))
                        .foregroundColor(CertCSSTheme.white)
                        .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 2)
                }
                
                Text("Tạo mới, nhập tệp .p12 và quản lý chứng chỉ ký ứng dụng của bạn")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(CertCSSTheme.white.opacity(0.96))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
                
                HStack(spacing: 10) {
                    SwiftUI.Button {
                        showCreateSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 13.5, weight: .bold))
                            Text("Tạo mới")
                                .font(.system(size: 12.5, weight: .bold))
                        }
                        .foregroundColor(CertCSSTheme.heroBlue)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                        .background(CertCSSTheme.heroPillBg)
                        .cornerRadius(13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(Color.white.opacity(0.28), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.18), radius: 4, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.team == nil)
                    .opacity(viewModel.team == nil ? 0.55 : 1.0)
                    
                    SwiftUI.Button {
                        importCertificatesAction()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "square.and.arrow.down.fill")
                                .font(.system(size: 13.5, weight: .bold))
                            Text("Nhập tệp")
                                .font(.system(size: 12.5, weight: .bold))
                        }
                        .foregroundColor(CertCSSTheme.white)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                        .background(CertCSSTheme.white.opacity(0.22))
                        .cornerRadius(13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(CertCSSTheme.white.opacity(0.45), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .padding(.horizontal, 12)
        }
        .background(CertCSSTheme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.32), lineWidth: 1.2)
        )
        .shadow(color: CertCSSTheme.blue.opacity(0.26), radius: 14, x: 0, y: 7)
    }
    
    private func pushDetailView(for cert: ALTX509Certificate) {
        let metadata = DeveloperPortalMetadata(
            identifier: cert.identifier,
            machineName: cert.machineName,
            machineIdentifier: cert.machineIdentifier,
            requesterEmail: cert.requesterEmail,
            requesterFirstName: cert.requesterFirstName,
            requesterLastName: cert.requesterLastName,
            displayName: cert.displayName,
            certificateType: cert.certificateType,
            certificateTypeName: cert.certificateTypeName,
            certificateTypeId: cert.certificateTypeId,
            platform: cert.platform,
            platformName: cert.platformName,
            isManaged: cert.isManaged,
            status: cert.status,
            ownerName: cert.ownerName,
            ownerId: cert.ownerId,
            autoRotationEnabled: cert.autoRotationEnabled,
            requestedDate: cert.requestedDate,
            serialNumDecimal: cert.serialNumDecimal
        )
        let detailVC = UIHostingController(
            rootView: CertificateDetailView(certificate: cert, portalMetadata: metadata, viewModel: viewModel)
                .preferredColorScheme(CertCSSTheme.savedColorScheme)
        )
        let rawMode = UserDefaults.standard.integer(forKey: "com.sidestore.settings.appearanceMode")
        detailVC.overrideUserInterfaceStyle = rawMode == 1 ? .light : (rawMode == 2 ? .dark : .unspecified)
        #if !os(tvOS)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        detailVC.navigationItem.scrollEdgeAppearance = appearance
        detailVC.navigationItem.standardAppearance   = appearance
        #endif
        presentingViewController?.navigationController?.pushViewController(detailVC, animated: true)
    }
    
    private func presentRevokeAlert(for cert: ALTX509Certificate) {
        let contentVC = RevokeAlertViewController()
        
        let alertController = UIAlertController(
            title: NSLocalizedString("Thu hồi chứng chỉ", comment: ""),
            message: NSLocalizedString("Bạn có chắc chắn muốn thu hồi chứng chỉ này không? Thao tác này sẽ xóa vĩnh viễn chứng chỉ trên máy chủ của Apple.", comment: ""),
            preferredStyle: .alert
        )
        
        alertController.setValue(contentVC, forKey: "contentViewController")
        
        let cancelAction = UIAlertAction(title: NSLocalizedString("Hủy", comment: ""), style: .cancel, handler: nil)
        let revokeAction = UIAlertAction(title: NSLocalizedString("Thu hồi", comment: ""), style: .destructive) { _ in
            let keepLocal = contentVC.isKeepLocalChecked
            viewModel.revokeCertificate(cert, keepLocal: keepLocal, presentingViewController: presentingViewController)
        }
        
        alertController.addAction(cancelAction)
        alertController.addAction(revokeAction)
        
        presentingViewController?.present(alertController, animated: true)
    }
    
    private func importPrivateKeyAction(for cert: ALTX509Certificate) {
        certificateToAddKeyFor = cert
        fileImportMode = .privateKey
        #if !os(tvOS)
        showFileImporter = true
        #else
        guard let topVC = presentingViewController ?? UIApplication.shared.topViewController() else { return }
        TVWebFileTransferManager.shared.startImport(
            acceptedExtensions: ["der", "key", "pem", "p12"],
            title: "Nhập khóa riêng tư (.der/.pem)",
            presentingVC: topVC
        ) { fileURL in
            guard let fileURL = fileURL else { return }
            do {
                let data = try Data(contentsOf: fileURL)
                viewModel.importPrivateKey(data: data, for: cert)
            } catch {
                viewModel.errorMessage = "Không thể đọc khóa riêng tư: " + error.localizedDescription
            }
            certificateToAddKeyFor = nil
        }
        #endif
    }
    
    private func importCertificatesAction() {
        fileImportMode = .certificate
        #if !os(tvOS)
        showFileImporter = true
        #else
        guard let topVC = presentingViewController ?? UIApplication.shared.topViewController() else { return }
        TVWebFileTransferManager.shared.startImport(
            acceptedExtensions: ["p12", "der", "pem", "cer", "crt"],
            title: "Nhập chứng chỉ",
            presentingVC: topVC
        ) { fileURL in
            guard let fileURL = fileURL else { return }
            viewModel.startBulkImport(urls: [fileURL])
        }
        #endif
    }
}

private struct LoadingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                    .tint(CertCSSTheme.blue)
                    .scaleEffect(1.2)
                Text("Đang xử lý...")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(CertCSSTheme.pureBlack)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .background(CertCSSTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous)
                    .stroke(CertCSSTheme.border, lineWidth: 1.1)
            )
            .shadow(color: CertCSSTheme.cardShadow, radius: 14, x: 0, y: 6)
        }
    }
}

private struct CreateCertificateSheetView: View {
    @ObservedObject var viewModel: CertificatesViewModel
    var presentingViewController: UIViewController?
    @Binding var isPresented: Bool

    @State private var machineName: String = "SideStore - \(UIDevice.current.name)"
    @State private var selectedCertificateType: CertificateType = .development

    private var isPaidWarningVisible: Bool {
        selectedCertificateType.isPaidOnly && !viewModel.isPaidAccount
    }

    private var canCreate: Bool {
        !machineName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func localizedCertificateTypeName(_ certType: CertificateType, forMenu: Bool = false) -> String {
        let raw = certType.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = raw.lowercased()

        if lower == "apple development" {
            return forMenu ? "Phát triển Apple (Apple Development)" : "Phát triển Apple (Apple Development)"
        } else if lower == "apple distribution" {
            return forMenu ? "Phân phối Apple (Apple Distribution)" : "Phân phối Apple (Apple Distribution)"
        } else if lower.contains("ios app development") || lower == "ios development" {
            return forMenu ? "Phát triển ứng dụng iOS (iOS Development)" : "Phát triển ứng dụng iOS"
        } else if lower.contains("ios distribution") {
            return forMenu ? "Phân phối iOS (App Store & Ad Hoc)" : "Phân phối iOS (App Store & Ad Hoc)"
        } else if lower == "mac development" {
            return forMenu ? "Phát triển ứng dụng Mac (Mac Development)" : "Phát triển ứng dụng Mac"
        } else if lower == "mac app distribution" {
            return forMenu ? "Phân phối ứng dụng Mac (Mac App Distribution)" : "Phân phối ứng dụng Mac"
        } else if lower.contains("mac installer") {
            return forMenu ? "Bộ cài đặt Mac (Mac Installer Distribution)" : "Phân phối bộ cài đặt Mac"
        } else if lower.contains("developer id application") {
            return forMenu ? "Ứng dụng Developer ID (Developer ID App)" : "Ứng dụng Developer ID"
        } else if lower.contains("developer id installer") {
            return forMenu ? "Bộ cài đặt Developer ID" : "Bộ cài đặt Developer ID"
        }

        return raw
    }

    var body: some View {
        NavigationView {
            ZStack {
                CertCSSTheme.bgGradient
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ZStack(alignment: .topTrailing) {
                            Circle()
                                .fill(Color.white.opacity(0.12))
                                .frame(width: 90, height: 90)
                                .offset(x: 28, y: -32)
                            
                            VStack(spacing: 5) {
                                HStack(spacing: 7) {
                                    Image(systemName: "plus.seal.fill")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                    Text("Khởi Tạo Chứng Chỉ Mới")
                                        .font(.system(size: 19.5, weight: .heavy, design: .rounded))
                                        .foregroundColor(CertCSSTheme.white)
                                }
                                Text("Đăng ký chứng chỉ trực tiếp với máy chủ Apple và lưu khóa riêng tư trên máy")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(CertCSSTheme.white.opacity(0.95))
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .padding(.horizontal, 12)
                        }
                        .background(CertCSSTheme.heroGradient)
                        .clipShape(RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous)
                                .stroke(Color.white.opacity(0.32), lineWidth: 1.2)
                        )
                        .shadow(color: CertCSSTheme.blue.opacity(0.24), radius: 12, x: 0, y: 5)
                        
                        VStack(alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 7) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(CertCSSTheme.blue.opacity(0.14))
                                            .frame(width: 22, height: 22)
                                        Image(systemName: "doc.badge.gearshape.fill")
                                            .font(.system(size: 11.5, weight: .heavy))
                                            .foregroundColor(CertCSSTheme.blue)
                                    }
                                    Text("THÔNG TIN CHỨNG CHỈ")
                                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                        .foregroundColor(CertCSSTheme.blue)
                                }
                                RoundedRectangle(cornerRadius: 1.75)
                                    .fill(CertCSSTheme.accentUnderlineGradient)
                                    .frame(width: 38, height: 3.5)
                            }
                            .padding(.leading, 4)
                            
                            VStack(spacing: 10) {
                                HStack(spacing: 8) {
                                    Text("Loại chứng chỉ")
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundColor(CertCSSTheme.pureBlack)
                                        .layoutPriority(1)
                                    
                                    Spacer(minLength: 4)
                                    
                                    Menu {
                                        ForEach(viewModel.availableCertificateTypes, id: \.rawValue) { certType in
                                            SwiftUI.Button {
                                                selectedCertificateType = certType
                                            } label: {
                                                HStack {
                                                    Text(localizedCertificateTypeName(certType, forMenu: true))
                                                    if selectedCertificateType == certType {
                                                        Image(systemName: "checkmark")
                                                    }
                                                }
                                            }
                                        }
                                    } label: {
                                        Text(localizedCertificateTypeName(selectedCertificateType, forMenu: false))
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundColor(CertCSSTheme.purple)
                                            .multilineTextAlignment(.trailing)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.72)
                                            .frame(maxWidth: .infinity, alignment: .trailing)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 13)
                                .background(CertCSSTheme.light)
                                .clipShape(RoundedRectangle(cornerRadius: CertCSSTheme.innerCornerRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: CertCSSTheme.innerCornerRadius, style: .continuous)
                                        .stroke(CertCSSTheme.innerBorder, lineWidth: 1)
                                )
                                
                                HStack(spacing: 8) {
                                    Text("Tên thiết bị")
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundColor(CertCSSTheme.pureBlack)
                                        .layoutPriority(1)
                                    
                                    Spacer(minLength: 4)
                                    
                                    TextField("Nhập tên thiết bị...", text: $machineName)
                                        .multilineTextAlignment(.trailing)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(CertCSSTheme.purple)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 13)
                                .background(CertCSSTheme.light)
                                .clipShape(RoundedRectangle(cornerRadius: CertCSSTheme.innerCornerRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: CertCSSTheme.innerCornerRadius, style: .continuous)
                                        .stroke(CertCSSTheme.innerBorder, lineWidth: 1)
                                )
                            }
                            .padding(14)
                            .background(CertCSSTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: CertCSSTheme.cornerRadius, style: .continuous)
                                    .stroke(CertCSSTheme.border, lineWidth: 1.1)
                            )
                            .shadow(color: CertCSSTheme.cardShadow, radius: 14, x: 0, y: 6)
                            
                            Text(isPaidWarningVisible
                                ? "⚠️ Loại chứng chỉ này yêu cầu Tài khoản Nhà phát triển Apple trả phí (Paid Developer Account)."
                                : "Chạm vào tên loại chứng chỉ màu tím để đổi loại khác và đặt tên thiết bị dễ nhớ để quản lý.")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(isPaidWarningVisible ? CertCSSTheme.magenta : CertCSSTheme.subText)
                                .padding(.horizontal, 4)
                                .padding(.top, 2)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Tạo chứng chỉ mới")
            #if !os(tvOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    SwiftUI.Button("Hủy") {
                        isPresented = false
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(CertCSSTheme.magenta)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SwiftUI.Button("Tạo ngay") {
                        let name = machineName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty else { return }
                        isPresented = false
                        viewModel.createCertificate(
                            machineName: name,
                            type: selectedCertificateType,
                            presentingViewController: presentingViewController
                        )
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(canCreate ? CertCSSTheme.blue : Color.gray)
                    .disabled(!canCreate)
                }
            }
        }
    }
}
