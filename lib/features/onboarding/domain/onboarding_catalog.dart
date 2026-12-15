/// One interest a student can pick (spec F2).
typedef Interest = ({String id, String label});

/// The interests and skills a student can pick during onboarding.
///
/// The live app gets the interest list from `GET /interests`; this copy is
/// the same list, used offline, by the mock backend, and to turn the labels
/// stored on a profile back into the ids the API takes.
abstract final class OnboardingCatalog {
  static const List<Interest> interestOptions = [
    (id: 'football', label: 'Football'),
    (id: 'afrobeats', label: 'Afrobeats'),
    (id: 'startups', label: 'Startups'),
    (id: 'coding', label: 'Coding'),
    (id: 'design', label: 'Design'),
    (id: 'debate', label: 'Debate'),
    (id: 'photography', label: 'Photography'),
    (id: 'gaming', label: 'Gaming'),
    (id: 'fashion', label: 'Fashion'),
    (id: 'film', label: 'Film'),
    (id: 'basketball', label: 'Basketball'),
    (id: 'volunteering', label: 'Volunteering'),
    (id: 'hiking', label: 'Hiking'),
    (id: 'cooking', label: 'Cooking'),
    (id: 'poetry', label: 'Poetry'),
    (id: 'fintech', label: 'Fintech'),
  ];

  /// The labels, in order.
  static final List<String> interests = [
    for (final interest in interestOptions) interest.label,
  ];

  /// Onboarding can't finish with fewer (spec F2).
  static const int minInterests = 3;

  /// The API id for [label], or a slug of it for a label this list lacks.
  static String interestId(String label) {
    for (final interest in interestOptions) {
      if (interest.label == label) {
        return interest.id;
      }
    }
    return label.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');
  }

  static const List<String> skills = [
    'Design',
    'Coding',
    'Testing',
    'Deploying',
    'Documentation',
    'Debugging',
    'User Research',
    'Feedback Analysis',
    'Collaboration',
    'Maintenance',
  ];
}
