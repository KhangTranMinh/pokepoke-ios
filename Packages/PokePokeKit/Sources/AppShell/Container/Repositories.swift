import AnalyticsDomain
import AppUpdateDomain
import AppearanceDomain
import AuthDomain
import ChatbotDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import HeartbeatDomain
import InAppMessageDomain
import PaymentDomain
import PokemonDomain
import QuizDomain

/// Mọi repository mà `AppContainer` cần: `live` đưa bản thật, test đưa fake (`makeContainer`).
struct Repositories {
    let pokemon: any PokemonRepository
    let favourites: any FavouritesRepository
    let auth: any AuthRepository
    let heartbeat: any HeartbeatRepository
    let appConfig: any AppConfigRepository
    let featureFlags: any FeatureFlagsRepository
    let credit: any CreditRepository
    let events: any EventRepository
    let quiz: any QuizRepository
    let chatbot: any ChatbotRepository
    let payment: any PaymentRepository
    let appearance: any AppearanceRepository
    let inAppMessage: any InAppMessageRepository
}
