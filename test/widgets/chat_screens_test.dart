import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/chat_list_cubit.dart';
import 'package:the_network_app/features/chat/presentation/chat_screen.dart';
import 'package:the_network_app/features/chat/presentation/chat_thread_cubit.dart';
import 'package:the_network_app/features/chat/presentation/chat_thread_screen.dart';
import 'package:the_network_app/features/chat/presentation/new_group_screen.dart';
import 'package:the_network_app/features/chat/presentation/requests_cubit.dart';
import 'package:the_network_app/features/chat/presentation/requests_screen.dart';
import 'package:the_network_app/features/compass/data/mock_compass_repository.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

import '../helpers.dart';

void main() {
  late MockBackend backend;

  Future<void> pump(WidgetTester tester, String initialLocation) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final chat = MockChatRepository(backend);
    final me = backend.users[demoUserId]!.toSummary();
    Widget named(String name) => Scaffold(body: Text('route: $name'));

    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: Routes.chat,
          builder: (context, state) => BlocProvider(
            create: (context) =>
                ChatListCubit(chat, pollInterval: null)..load(),
            child: const ChatScreen(),
          ),
        ),
        GoRoute(
          path: Routes.messageRequests,
          builder: (context, state) => BlocProvider(
            create: (context) => RequestsCubit(chat)..load(),
            child: const RequestsScreen(),
          ),
        ),
        GoRoute(
          path: Routes.newGroup,
          builder: (context, state) => BlocProvider(
            create: (context) => CreateGroupCubit(
              chat: chat,
              people: MockPeopleRepository(backend),
            ),
            child: const NewGroupScreen(universityName: 'ALU'),
          ),
        ),
        GoRoute(
          path: Routes.conversationPattern,
          builder: (context, state) => BlocProvider(
            create: (context) => ChatThreadCubit(
              repository: chat,
              profiles: MockProfileRepository(backend),
              me: me,
              conversationId: state.pathParameters['conversationId'],
              pollInterval: null,
              compass: MockCompassRepository(backend),
            )..load(),
            child: const ChatThreadScreen(),
          ),
        ),
        GoRoute(
          path: Routes.userPattern,
          builder: (context, state) =>
              named('user ${state.pathParameters['userId']}'),
        ),
        GoRoute(
          path: Routes.people,
          builder: (context, state) => named('people'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  String nameOf(String userId) => backend.users[userId]!.displayName;

  Future<void> openTab(WidgetTester tester, ChatTab tab) async {
    await tester.tap(find.text(tab.label));
    await tester.pumpAndSettle();
  }

  setUp(() => backend = createBackend(now: DateTime(2026, 11, 11, 12)));

  group('chat tab (F10.1)', () {
    testWidgets('opens on Favourites with a streak chip', (tester) async {
      await pump(tester, Routes.chat);

      expect(find.text(nameOf('u_kenny')), findsOneWidget);
      expect(find.textContaining('You: Almost!'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Streak: 3 weeks in a row')),
        findsOneWidget,
      );
      expect(find.text(nameOf('u_maria')), findsNothing);
    });

    testWidgets('Chats lists DMs, the requests row and the streak explainer', (
      tester,
    ) async {
      await pump(tester, Routes.chat);
      await openTab(tester, ChatTab.chats);

      expect(find.text(nameOf('u_maria')), findsOneWidget);
      expect(find.text('Amazing, see you there 🙌'), findsOneWidget);
      expect(find.text('Message requests'), findsOneWidget);
      expect(find.text('New people'), findsOneWidget);
      expect(find.text('How streaks work'), findsOneWidget);
    });

    testWidgets('Groups shows Create a group and sections', (tester) async {
      await pump(tester, Routes.chat);
      await openTab(tester, ChatTab.groups);

      expect(find.text('Create a group'), findsOneWidget);
      expect(find.text('Country · you can be in one'), findsOneWidget);
      expect(find.text('Clubs'), findsOneWidget);
      expect(find.textContaining('Shola: '), findsWidgets);
    });

    testWidgets('a student with no groups is told where they come from', (
      tester,
    ) async {
      final newcomer = backend.createUser(
        email: 'newcomer@alustudent.com',
        university: Universities.alu,
      );
      backend.currentUserId = newcomer.id;
      await pump(tester, Routes.chat);
      await openTab(tester, ChatTab.groups);

      expect(find.text('Create a group'), findsOneWidget);
      expect(find.textContaining('class and country groups'), findsOneWidget);
    });

    testWidgets('favouriting from ••• moves the row, with Undo', (
      tester,
    ) async {
      await pump(tester, Routes.chat);
      await openTab(tester, ChatTab.groups);

      await tester.tap(find.byTooltip('Actions for Nigeria'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Favourite'));
      await tester.pumpAndSettle();

      expect(find.text('Nigeria added to Favourites'), findsOneWidget);
      expect(find.byTooltip('Actions for Nigeria'), findsNothing);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Actions for Nigeria'), findsOneWidget);
    });

    testWidgets('swiping left archives', (tester) async {
      await pump(tester, Routes.chat);
      await openTab(tester, ChatTab.chats);

      await tester.drag(find.text(nameOf('u_maria')), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(find.text(nameOf('u_maria')), findsNothing);
      expect(find.textContaining('archived'), findsOneWidget);
      await openTab(tester, ChatTab.archived);
      expect(find.text(nameOf('u_maria')), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('offers "Try again" when offline', (tester) async {
      backend.offline = true;
      await pump(tester, Routes.chat);

      expect(find.text('Try again'), findsOneWidget);
      backend.offline = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text(nameOf('u_kenny')), findsOneWidget);
    });

    testWidgets('opens a conversation and clears its dot on return', (
      tester,
    ) async {
      await pump(tester, Routes.chat);
      await openTab(tester, ChatTab.chats);

      await tester.tap(find.text(nameOf('u_maria')));
      await tester.pumpAndSettle();
      expect(find.text('Amazing, see you there 🙌'), findsOneWidget);
      expect(find.byTooltip('Send'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('${nameOf('u_maria')}, unread')),
        findsNothing,
      );
    });
  });

  group('message requests (F10.2)', () {
    testWidgets('accepting opens the chat', (tester) async {
      await pump(tester, Routes.messageRequests);

      expect(find.text(nameOf('u_amara')), findsOneWidget);
      expect(find.textContaining('photo walk'), findsOneWidget);
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Send'), findsOneWidget);
    });

    testWidgets('deleting removes it', (tester) async {
      await pump(tester, Routes.messageRequests);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text(nameOf('u_amara')), findsNothing);
      expect(find.textContaining('No requests'), findsOneWidget);
    });

    testWidgets('opened from a chat, a request shows Accept and Delete '
        'instead of the composer', (tester) async {
      await pump(tester, Routes.conversation('c_amara'));

      expect(find.text('Accept'), findsOneWidget);
      expect(find.byTooltip('Send'), findsNothing);

      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Send'), findsOneWidget);
    });
  });

  group('conversation (F10.3)', () {
    testWidgets('sends a message and clears the box', (tester) async {
      await pump(tester, Routes.conversation('c_kenny'));

      await tester.enterText(find.byType(TextField), 'Shipped it!');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      expect(find.text('Shipped it!'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, isEmpty);
    });

    testWidgets('Send is disabled while the box is empty', (tester) async {
      await pump(tester, Routes.conversation('c_kenny'));

      final send = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_upward_rounded),
      );
      expect(send.onPressed, isNull);
      expect(find.text('Message Kenny'), findsOneWidget);
    });

    testWidgets('a failed message can be sent again', (tester) async {
      await pump(tester, Routes.conversation('c_kenny'));
      backend.offline = true;

      await tester.enterText(find.byType(TextField), 'Hello?');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Not sent. Tap to try again.'), findsOneWidget);
      expect(find.textContaining("You're offline"), findsOneWidget);

      backend.offline = false;
      await tester.tap(find.text('Hello?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send again'));
      await tester.pumpAndSettle();
      expect(find.text('Not sent. Tap to try again.'), findsNothing);
      expect(backend.chat.messagesIn('c_kenny').last.text, 'Hello?');
    });

    testWidgets('names senders in a group', (tester) async {
      await pump(tester, Routes.conversation('g_ng'));

      expect(find.text(nameOf('u_shola')), findsWidgets);
      expect(find.text('2 members'), findsOneWidget);
    });

    testWidgets("the header opens the other student's profile", (tester) async {
      await pump(tester, Routes.conversation('c_maria'));

      await tester.tap(find.bySemanticsLabel(RegExp(r'profile$')));
      await tester.pumpAndSettle();

      expect(find.text('route: user u_maria'), findsOneWidget);
    });

    testWidgets('a new chat shows the first-conversation card', (tester) async {
      final fresh = backend.chat.directBetween(demoUserId, 'u_kennys');
      await pump(tester, Routes.conversation(fresh.id));

      final first = backend.users['u_kennys']!.firstName;
      expect(find.text('You and $first'), findsOneWidget);
      expect(
        find.textContaining('Your first message arrives as a request'),
        findsOneWidget,
      );
    });

    testWidgets('Compass openers fill the composer and never send', (
      tester,
    ) async {
      final fresh = backend.chat.directBetween(demoUserId, 'u_kennys');
      await pump(tester, Routes.conversation(fresh.id));
      final before = backend.chat.messagesIn(fresh.id).length;

      expect(
        find.text('Not sure how to start? Compass suggests'),
        findsOneWidget,
      );
      final opener = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('opener-0')),
              matching: find.byType(Text),
            ),
          )
          .data!;
      await tester.tap(find.byKey(const Key('opener-0')));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, opener);
      // Hidden once there's text; nothing was sent.
      expect(find.byKey(const Key('chat-openers')), findsNothing);
      expect(backend.chat.messagesIn(fresh.id).length, before);
    });

    testWidgets('no openers once you have messaged', (tester) async {
      await pump(tester, Routes.conversation('c_amara'));
      expect(find.byKey(const Key('chat-openers')), findsNothing);
    });

    testWidgets('the Chat header has a quiet Compass button', (tester) async {
      await pump(tester, Routes.chat);
      expect(find.byKey(const Key('chat-compass')), findsOneWidget);
    });

    testWidgets('after the one request message, sending waits', (tester) async {
      final fresh = backend.chat.directBetween(demoUserId, 'u_kennys');
      await pump(tester, Routes.conversation(fresh.id));

      await tester.enterText(find.byType(TextField), 'Hi there!');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('request-waiting')), findsOneWidget);
      expect(find.text('Request sent'), findsOneWidget);
      expect(find.byTooltip('Send'), findsNothing);
    });

    testWidgets('a system message is centred text', (tester) async {
      backend.chat.addMessage(
        conversationId: 'c_amara',
        senderId: demoUserId,
        text: 'Of course!',
      );
      await pump(tester, Routes.conversation('c_amara'));

      expect(find.text(streakStartedText), findsOneWidget);
    });

    testWidgets('shows who is typing', (tester) async {
      backend.chat.setTyping('c_maria', 'u_maria');
      await pump(tester, Routes.conversation('c_maria'));

      expect(find.byKey(const Key('typing')), findsOneWidget);
    });

    testWidgets('deleting your message leaves "Message deleted"', (
      tester,
    ) async {
      await pump(tester, Routes.conversation('c_kenny'));

      await tester.longPress(
        find.text('Almost! Sharing it with the cohort tonight.'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete for everyone'));
      await tester.pumpAndSettle();

      expect(find.text('Message deleted'), findsOneWidget);
    });
  });

  group('new group (F10.5)', () {
    testWidgets('Create is off until the name is valid, then it goes live', (
      tester,
    ) async {
      await pump(tester, Routes.newGroup);

      AppButtonFinder.expectDisabled(tester);
      await tester.enterText(find.byKey(const Key('group-name')), 'Night owls');
      await tester.pump();
      expect(find.text('Anyone at ALU can find and join'), findsOneWidget);
      await tester.tap(find.text('Create group'));
      await tester.pumpAndSettle();

      expect(find.text('Night owls is live'), findsOneWidget);
      expect(
        find.textContaining('You are the admin and can add moderators.'),
        findsOneWidget,
      );
    });

    testWidgets('a taken name says so under the field', (tester) async {
      await pump(tester, Routes.newGroup);

      await tester.enterText(
        find.byKey(const Key('group-name')),
        'Coding Club',
      );
      await tester.pump();
      await tester.tap(find.text('Create group'));
      await tester.pumpAndSettle();

      expect(
        find.text('A group with that name already exists.'),
        findsOneWidget,
      );
    });
  });
}

/// The Create group button, found by its label.
abstract final class AppButtonFinder {
  static void expectDisabled(WidgetTester tester) {
    final button = find.ancestor(
      of: find.text('Create group'),
      matching: find.byWidgetPredicate(
        (w) => w is ButtonStyleButton || w is InkWell || w is GestureDetector,
      ),
    );
    final widgets = tester.widgetList(button).toList();
    final enabled = widgets.any(
      (w) =>
          (w is ButtonStyleButton && w.onPressed != null) ||
          (w is InkWell && w.onTap != null) ||
          (w is GestureDetector && w.onTap != null),
    );
    expect(enabled, isFalse);
  }
}
