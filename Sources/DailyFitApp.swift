import SwiftUI
import UserNotifications

struct Move: Identifiable {
    var id: String { name }
    let name: String
    let detail: String
    let guide: String
}
let moves: [Move] = [
    Move(name: "Warm-up", detail: "5 min", guide: "March in place and gently circle your arms."),
    Move(name: "Bodyweight squats", detail: "10 reps", guide: "Sit hips back, keep feet flat, then stand up."),
    Move(name: "Wall push-ups", detail: "10 reps", guide: "Place hands on a wall, bend elbows and push back."),
    Move(name: "Plank", detail: "20 sec", guide: "Keep your body straight and breathe normally. Use knees for support if needed."),
    Move(name: "Walking", detail: "15 min", guide: "Walk at a comfortable pace in a safe area."),
    Move(name: "Stretching", detail: "5 min", guide: "Stretch gently without bouncing or forcing the movement.")
]
let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
let plans = [[0,1,2,3,5],[0,4,5],[0,1,2,3,5],[4,5],[0,1,2,3,5],[4,5],[]]
func dateKey(_ date: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
}
func dayIndex(_ date: Date) -> Int { (Calendar.current.component(.weekday, from: date) + 5) % 7 }
@MainActor final class Fitness: ObservableObject {
    @Published var completed: [String: [Int]] = UserDefaults.standard.dictionary(forKey: "completed") as? [String: [Int]] ?? [:] { didSet { UserDefaults.standard.set(completed, forKey: "completed") } }
    @Published var finished: [String] = UserDefaults.standard.stringArray(forKey: "finished") ?? [] { didSet { UserDefaults.standard.set(finished, forKey: "finished") } }
    @Published var schedule: [[Int]] = UserDefaults.standard.array(forKey: "schedule") as? [[Int]] ?? plans { didSet { UserDefaults.standard.set(schedule, forKey: "schedule") } }
    func toggle(_ move: Int, _ date: Date) {
        let key = dateKey(date); var list = completed[key] ?? []
        if list.contains(move) { list.removeAll { $0 == move }; finished.removeAll { $0 == key } } else { list.append(move) }
        completed[key] = list
        let plan = schedule[dayIndex(date)]
        if !plan.isEmpty && plan.allSatisfy({ list.contains($0) }) && !finished.contains(key) { finished.append(key) }
    }
    func reminder(_ enabled: Bool, hour: Int, minute: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["dailyfit"])
        guard enabled else { return true }
        do {
            guard try await center.requestAuthorization(options: [.alert,.sound,.badge]) else { return false }
            let content = UNMutableNotificationContent(); content.title = "DailyFit Workout"; content.body = "Time to move! Open DailyFit for today's workout."; content.sound = .default
            var c = DateComponents(); c.hour = hour; c.minute = minute
            try await center.add(UNNotificationRequest(identifier: "dailyfit", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: c, repeats: true)))
            return true
        } catch { return false }
    }
}
let accent = Color(red: 1, green: 0.42, blue: 0.12)
let navy = Color(red: 0.06, green: 0.10, blue: 0.18)
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { VStack(alignment: .leading, spacing: 12) { content }.frame(maxWidth: .infinity, alignment: .leading).padding(18).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20)) }
}
@main struct DailyFitApp: App {
    @StateObject private var model = Fitness()
    var body: some Scene { WindowGroup { Root().environmentObject(model).tint(accent) } }
}
struct Root: View {
    var body: some View {
        TabView {
            NavigationStack { Workout(date: Date(), title: "Today") }.tabItem { Label("Today", systemImage: "house.fill") }
            NavigationStack { Schedule() }.tabItem { Label("Schedule", systemImage: "calendar") }
            NavigationStack { History() }.tabItem { Label("History", systemImage: "chart.bar.fill") }
            NavigationStack { SettingsView() }.tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}
struct Workout: View {
    @EnvironmentObject var model: Fitness
    let date: Date
    let title: String
    @State private var guide: Int? = nil
    var body: some View {
        let plan = model.schedule[dayIndex(date)]
        let done = model.completed[dateKey(date)] ?? []
        let count = plan.filter { done.contains($0) }.count
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Label(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()), systemImage: "calendar").font(.subheadline).foregroundStyle(.white.opacity(0.8))
                    Text(plan.isEmpty ? "Recovery day" : "Today's workout").font(.largeTitle.bold()).foregroundStyle(.white)
                    ProgressView(value: Double(count), total: Double(max(1,plan.count))).tint(accent)
                    Text("\(count) of \(plan.count) exercises completed").font(.subheadline).foregroundStyle(.white)
                }.padding(22).frame(maxWidth: .infinity, alignment: .leading).background(LinearGradient(colors: [navy, Color(red: 0.14, green: 0.25, blue: 0.39)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24))
                if plan.isEmpty { Panel { Text("Rest and recover today."); Text("A gentle walk is optional.").foregroundStyle(.secondary) } }
                ForEach(plan, id: \.self) { i in
                    Panel {
                        HStack {
                            Button { model.toggle(i,date) } label: { Image(systemName: done.contains(i) ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(accent) }
                            VStack(alignment: .leading) { Text(moves[i].name).font(.headline); Text(moves[i].detail).font(.subheadline).foregroundStyle(.secondary) }
                            Spacer()
                            Button { guide = i } label: { Image(systemName: "info.circle").font(.title3) }
                        }
                    }
                }
                NavigationLink { TimerView() } label: { Label("Workout Timer", systemImage: "timer").frame(maxWidth: .infinity).padding().background(accent, in: RoundedRectangle(cornerRadius: 16)).foregroundStyle(.white) }
            }.padding()
        }.navigationTitle(title).sheet(item: $guide) { i in
            NavigationStack { VStack(alignment: .leading, spacing: 16) { Text(moves[i].name).font(.largeTitle.bold()); Text(moves[i].detail); Text(moves[i].guide); Text("Stop if you feel pain or dizziness.").foregroundStyle(.secondary); Spacer() }.padding().navigationTitle("Exercise Guide").toolbar { Button("Done") { guide = nil } } }
        }
    }
}
extension Int: @retroactive Identifiable { public var id: Int { self } }
struct Schedule: View {
    @EnvironmentObject var model: Fitness
    var body: some View {
        List {
            ForEach(0..<7) { d in
                NavigationLink { EditDay(day: d) } label: {
                    VStack(alignment: .leading, spacing: 5) { Text(days[d]).font(.headline); Text(model.schedule[d].isEmpty ? "Rest day" : "\(model.schedule[d].count) exercises").foregroundStyle(.secondary) }
                }
            }
        }.navigationTitle("Weekly Schedule")
    }
}
struct EditDay: View {
    @EnvironmentObject var model: Fitness
    let day: Int
    var body: some View {
        List {
            Section("Select exercises") {
                ForEach(moves) { m in
                    let i = moves.firstIndex { $0.id == m.id }!
                    Button {
                        var s = model.schedule
                        if s[day].contains(i) { s[day].removeAll { $0 == i } } else { s[day].append(i); s[day].sort() }
                        model.schedule = s
                    } label: { HStack { Text(m.name).foregroundStyle(.primary); Spacer(); Image(systemName: model.schedule[day].contains(i) ? "checkmark.circle.fill" : "circle") } }
                }
            }
            Button("Set as Rest Day", role: .destructive) { var s = model.schedule; s[day] = []; model.schedule = s }
        }.navigationTitle(days[day])
    }
}
struct History: View {
    @EnvironmentObject var model: Fitness
    var body: some View {
        List {
            Section("Completed workouts") {
                if model.finished.isEmpty { Text("No completed workouts yet.").foregroundStyle(.secondary) }
                ForEach(model.finished.sorted(by: >), id: \.self) { key in Label(key, systemImage: "checkmark.circle.fill") }
            }
            Section("Exercise activity") {
                ForEach(model.completed.keys.sorted(by: >), id: \.self) { key in HStack { Text(key); Spacer(); Text("\(model.completed[key]?.count ?? 0) exercises").foregroundStyle(.secondary) } }
            }
        }.navigationTitle("History")
    }
}
struct SettingsView: View {
    @EnvironmentObject var model: Fitness
    @AppStorage("reminderEnabled") private var enabled = false
    @AppStorage("reminderHour") private var hour = 19
    @AppStorage("reminderMinute") private var minute = 0
    @State private var time = Date()
    @State private var warning = false
    var body: some View {
        Form {
            Section("Daily reminder") {
                Toggle("Enable reminder", isOn: $enabled)
                DatePicker("Reminder time", selection: $time, displayedComponents: .hourAndMinute)
            }
            Section("About") { Text("DailyFit • English"); Text("Workouts and history are stored on this device.") }
        }.navigationTitle("Settings")
        .onAppear { time = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date() }
        .onChange(of: enabled) { _, _ in update() }
        .onChange(of: time) { _, value in
            hour = Calendar.current.component(.hour, from: value); minute = Calendar.current.component(.minute, from: value); update()
        }
        .alert("Notifications unavailable", isPresented: $warning) { Button("OK", role: .cancel) {} } message: { Text("Allow notifications for DailyFit in iPhone Settings.") }
    }
    func update() { Task { let ok = await model.reminder(enabled, hour: hour, minute: minute); if !ok { enabled = false; warning = true } } }
}
struct TimerView: View {
    @State private var seconds = 60
    @State private var running = false
    let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        VStack(spacing: 24) {
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).font(.system(size: 64, weight: .bold, design: .monospaced))
            HStack { ForEach([20,30,60,90], id: \.self) { n in Button("\(n)s") { running = false; seconds = n }.buttonStyle(.bordered) } }
            Button(running ? "Pause" : "Start") { if seconds > 0 { running.toggle() } }.buttonStyle(.borderedProminent)
            Button("Reset 60s") { running = false; seconds = 60 }
        }.padding().navigationTitle("Workout Timer").onReceive(tick) { _ in if running && seconds > 0 { seconds -= 1; if seconds == 0 { running = false; UINotificationFeedbackGenerator().notificationOccurred(.success) } } }.onDisappear { running = false }
    }
}
