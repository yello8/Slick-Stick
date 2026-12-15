
import SwiftUI

@main
struct SlickStickApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.08, green: 0.09, blue: 0.12)
                    .ignoresSafeArea()

                VStack(spacing: 20) {
                    Text("SLICK STICK")
                        .font(.largeTitle)
                        .fontWeight(.black)
                        .foregroundColor(.white)

                    Text("POOL TOURNAMENTS")
                        .font(.caption)
                        .tracking(4)
                        .foregroundColor(.orange)

                    Spacer()

                    Image(systemName: "8.circle.fill")
                        .font(.system(size: 110))
                        .foregroundColor(.yellow)

                    Text("PLAY. COMPETE. WIN.")
                        .font(.headline)
                        .foregroundColor(.white)

                    Spacer()

                    Button(action: {}) {
                        Text("FIND TOURNAMENTS")
                            .fontWeight(.bold)
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.orange)
                            .cornerRadius(12)
                    }

                    Button(action: {}) {
                        Text("CREATE TOURNAMENT")
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.gray.opacity(0.3))
                            .cornerRadius(12)
                    }
                }
                .padding(25)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }
}
