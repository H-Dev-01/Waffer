//
//  ProfileKeys.swift
//  Waffer
//
//  UserDefaults keys for the signed-in customer's profile, shared between features
//  so no one types the key as a string literal.
//  Written by AUTH (AccountStore, Hussain Mohammed) when someone signs in or edits
//  their profile; read by F03 (the customer's name on a pickup order, shown to the
//  seller in F09) and F04 (the Rewards greeting).
//

import Foundation

enum ProfileKeys {
    /// The customer's first name, e.g. "Ahmed". Empty when no one is signed in.
    static let firstName = "profile.firstName"
}
