//
//  PickupSettingsView.swift
//  Waffer
//
//  F09 – Screen 9.5 Pickup Settings
//  Figma: PickupSettings_Abbas_202300580
//  Developer: Abbas Naser (202300580) · Tester: Ali Khalifa (202303526)
//

import SwiftUI
import MapKit

struct PickupSettingsView: View {
    @Environment(PickupSettingsStore.self) private var store
    @Environment(OrderStore.self) private var orders
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(\.dismiss) private var dismiss

    @State private var draft: PickupSettings?
    @State private var camera: MapCameraPosition = .automatic
    @State private var editingHours: OpeningHours?
    @State private var showErrors = false

    private var business: Business { merchantOffers.business }

    var body: some View {
        ScrollView {
            if let binding = Binding($draft) {
                let errors = binding.wrappedValue.validationErrors()
                VStack(alignment: .leading, spacing: 16) {
                    // 2 Location map – move the map to put the pin on the pickup point
                    VStack(alignment: .leading, spacing: 6) {
                        Map(position: $camera, interactionModes: [.pan, .zoom])
                            .mapStyle(.standard(pointsOfInterest: .excludingAll))
                            .onMapCameraChange(frequency: .onEnd) { context in
                                binding.wrappedValue.latitude = context.region.center.latitude
                                binding.wrappedValue.longitude = context.region.center.longitude
                            }
                            .overlay {
                                BusinessPinLabel(name: business.name, symbol: business.symbol)
                                    .offset(y: -18)
                                    .allowsHitTesting(false)
                            }
                            .frame(height: 170)
                            .clipShape(.rect(cornerRadius: WafferTheme.cornerRadius))
                            .accessibilityLabel("Pickup location map")
                        Text("Move the map so the pin sits where customers collect.")
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                    }

                    // 3 Address
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Address").font(.subheadline.weight(.semibold))
                        TextField("House, road, block and area", text: binding.address, axis: .vertical)
                            .lineLimit(1...3)
                            .padding(14)
                            .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .stroke(showErrors && errors[.address] != nil ? WafferTheme.red : WafferTheme.border))
                        if showErrors, let message = errors[.address] { ErrorText(message) }
                    }

                    // 4 Opening hours
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Opening hours").sectionLabel()
                        VStack(spacing: 0) {
                            ForEach(Array(binding.wrappedValue.hours.enumerated()), id: \.element.id) { index, hours in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hours.title).font(.subheadline.weight(.semibold))
                                        Text(hours.summary).font(.caption).foregroundStyle(WafferTheme.muted)
                                    }
                                    Spacer()
                                    Button("Edit") { editingHours = hours }
                                        .fontWeight(.semibold)
                                        .foregroundStyle(WafferTheme.red)
                                        .accessibilityLabel("Edit \(hours.title) hours")
                                }
                                .padding(14)
                                if index < binding.wrappedValue.hours.count - 1 { Divider() }
                            }
                        }
                        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius)
                            .stroke(showErrors && errors[.hours] != nil ? WafferTheme.red : WafferTheme.border))
                        if showErrors, let message = errors[.hours] { ErrorText(message) }
                    }

                    // 5 Slot settings
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Slot length").font(.subheadline.weight(.semibold))
                            Picker("Slot length", selection: binding.slotLength) {
                                ForEach(PickupSettings.slotLengthOptions, id: \.self) { Text("\($0) min").tag($0) }
                            }
                            .labelsHidden()
                            .tint(WafferTheme.ink)
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                            .padding(.horizontal, 8)
                            .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Max orders per slot").font(.subheadline.weight(.semibold))
                            Stepper(value: binding.maxOrdersPerSlot, in: 1...20) {
                                Text("\(binding.wrappedValue.maxOrdersPerSlot)").monospacedDigit()
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 50)
                            .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                        }
                    }

                    // Only times that still have room, so it agrees with what customers see.
                    let slots = orders.openPickupTimes(binding.wrappedValue.slotTimes(), for: business,
                                                       maxOrdersPerSlot: binding.wrappedValue.maxOrdersPerSlot)
                    Text(slots.isEmpty
                         ? "No pickup times left today with these hours."
                         : "Customers can pick from \(slots.count) slot\(slots.count == 1 ? "" : "s") left today, starting \(slots[0].formatted(date: .omitted, time: .shortened)).")
                        .font(.caption)
                        .foregroundStyle(WafferTheme.muted)

                    // 6 Save
                    Button("Save settings") {
                        showErrors = true
                        guard errors.isEmpty else { return }
                        store.save(binding.wrappedValue, for: business)
                        dismiss()
                    }
                    .buttonStyle(.wafferPrimary)
                    Text("Changes apply to new orders. Orders already placed keep their pickup time.")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
                .padding(16)
            }
        }
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .wafferScreen("Pickup settings")
        .onAppear(perform: load)
        .sheet(item: $editingHours) { hours in
            OpeningHoursSheet(hours: hours) { updated in
                guard let index = draft?.hours.firstIndex(where: { $0.id == updated.id }) else { return }
                draft?.hours[index] = updated
            }
        }
    }

    private func load() {
        guard draft == nil else { return }
        let settings = store.settings(for: business) ?? .defaults(for: business)
        draft = settings
        camera = .region(MKCoordinateRegion(center: settings.coordinate,
                                            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)))
    }
}

/// The red name pin used on the settings map.
private struct BusinessPinLabel: View {
    let name: String
    let symbol: String

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ArtworkView(symbol: symbol, cornerRadius: 12, symbolScale: 0.5)
                    .frame(width: 24, height: 24)
                    .clipShape(.circle)
                Text(name).font(.caption.weight(.bold)).foregroundStyle(.white)
            }
            .padding(.leading, 4)
            .padding(.trailing, 10)
            .padding(.vertical, 4)
            .background(WafferTheme.red, in: .capsule)
            Image(systemName: "triangle.fill")
                .font(.system(size: 8))
                .rotationEffect(.degrees(180))
                .foregroundStyle(WafferTheme.red)
                .offset(y: -2)
        }
        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
    }
}

/// Edit one row of opening hours.
private struct OpeningHoursSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var hours: OpeningHours
    let onSave: (OpeningHours) -> Void

    private func date(_ minutes: Int) -> Date {
        Calendar.current.startOfDay(for: .now).addingTimeInterval(Double(minutes) * 60)
    }

    private func minutes(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Open for pickup", isOn: $hours.isOpen).tint(WafferTheme.red)
                if hours.isOpen {
                    DatePicker("Opens", selection: Binding(get: { date(hours.opensAt) },
                                                           set: { hours.opensAt = minutes($0) }),
                               displayedComponents: .hourAndMinute)
                    DatePicker("Closes", selection: Binding(get: { date(hours.closesAt) },
                                                            set: { hours.closesAt = minutes($0) }),
                               displayedComponents: .hourAndMinute)
                    if hours.closingMinute <= hours.opensAt {
                        ErrorText("Closing time must be after opening time.")
                    }
                    // Review on #75: a time after midnight (1:00 AM) counts as before opening.
                    Text("Pickup ends by midnight. Choose 12:00 AM to stay open until the end of the day.")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
            }
            .navigationTitle(hours.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(hours)
                        dismiss()
                    }
                    .disabled(hours.isOpen && hours.closingMinute <= hours.opensAt)
                }
            }
        }
        .tint(WafferTheme.red)
        .presentationDetents([.medium])
    }
}

#Preview {
    NavigationStack { PickupSettingsView() }
        .environment(PickupSettingsStore())
        .environment(OrderStore())
        .environment(MerchantOfferStore())
}
