// import 'dart:ffi';

import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:todo_app/components/add_task_field.dart';
import 'package:todo_app/components/right_sidepanel.dart';
import 'package:todo_app/components/title_field.dart';
import 'package:todo_app/database.dart';
import 'package:todo_app/nav_controller.dart';
import 'dart:math' as math;


// TODO: While right sidepanel is open and you delete another task it gets closed - FIX THIS
// TODO: Might wanna build a faster mini calendar for choosing a date. The current one I'm using is kinda slow.
/*  
TODO: When switching between lists, the tasks stays a little than it should. Like you can still see the task(s) even when
the name of the list has changed. Might need to change the order(remove tasks then change name > change name then add tasks) or 
add a delay to name change.

*/



class SpecialLists {
  static const int myDay = 1;
  static const int important = 2;
  static const int tasks = 3;
}


void main() async {

  //! Splash screen - cant find one for linux or desktop.
  //! There exists one for ios, android and web tho.

  runApp(
    MultiProvider(
      providers: [
        Provider<AppDB>(
          create: (_) => AppDB(),
          dispose: (_, db) => db.close(),
          child: MyApp(),
        ),
        ChangeNotifierProvider(
          create: (_) => NavController(),
        ),
      ],
      child: MyApp(),
    ),
  );
  
}

class MyApp extends StatelessWidget {

  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          primary: Colors.black,
          surface: Colors.white,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(splashFactory: NoSplash.splashFactory)
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(splashFactory: NoSplash.splashFactory)
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(splashFactory: NoSplash.splashFactory)
        ),
        listTileTheme: ListTileThemeData(
          selectedTileColor: Colors.grey.shade700.withValues(alpha: 0.5),
          selectedColor: Colors.white,
          textColor: Colors.white,
          
        )
      ),
      // home: NavigationPanel(database: database),
      //MARK: MAIN?
      home: Scaffold(
        body: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            NavigationPanel2(
            ),
            MainPage(
            ),
            //RightSidePanel/TaskInfo
            TaskInfo( 
            ),
          ]
        )      
      )
    );
  }
}


//MARK: Nav Panel
class NavigationPanel2 extends StatefulWidget {
  const NavigationPanel2({
    super.key,
  });

  @override
  State<NavigationPanel2> createState() => _NavigationPanel2State();
}

class _NavigationPanel2State extends State<NavigationPanel2> {

  final listKey = GlobalKey();


  @override
  Widget build(BuildContext context) {

    final db = context.read<AppDB>();
    final selectedTabIndex = context.select<NavController, int>((i) => i.navIndex);


    return CustomPanel(
      sidePanelWidth: 220,
      padding: null,
      bottomBar: Material(
        type: MaterialType.transparency,
        child: ListTile(
          leading: Icon(Icons.add, color: Colors.white, size: 20),
          title: Text("New list"),
          hoverColor: Colors.grey.shade800,
          onTap: () async {
            
            final newList = await db.transaction(() async {
              
              final row = await db.getMaxPositionAndCountTaskOrList(getListMaxPos: true);

              final newPosition = row.maxPos + 1000;
              final size = row.count - 3;

              final newList = await db.into(db.todoLists).insertReturning(TodoListsCompanion.insert(
                name: Value("Untitled list ${size + 1}"),
                position: newPosition,
              ));

              return newList;
            });

            if(!mounted) return print("Error: not mounted");
            
            setState(() {
              context.read<NavController>().setNavListNameAndIndex(newList.name!, newList.id);
            });
            
          },
        ),
      ),
      child: StreamBuilder(
        stream: db.watchTaskCountPerList(),
        builder: (context, snapshot) {


                    
          if (snapshot.hasError) {
            return Text("Error: ${snapshot.error}", style: TextStyle(color: Colors.white));
          }


          final Map listTaskCount = snapshot.data ?? {};
          
          if (listTaskCount.isEmpty) {
            print("DATA is empty");
          }

          return SingleChildScrollView(
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
          
                  NavListTile(title: "My Day", listID: 1, selectedTabIndex: selectedTabIndex, taskCount: listTaskCount["myday"]),
                  NavListTile(title: "Important", listID: 2, selectedTabIndex: selectedTabIndex, taskCount: listTaskCount["starred"]),
                  NavListTile(title: "Tasks", listID: 3, selectedTabIndex: selectedTabIndex, taskCount: listTaskCount[3]),
                  
                  Divider(),
          
                  //MARK: User Lists
                  StreamBuilder(
                    stream: db.watchUserLists(),
                    builder: (context, snapshot) {
          
                      if (snapshot.hasError) {
                        return Text("Error: ${snapshot.error}", style: TextStyle(color: Colors.white));
                      }
          
          
                      final data = snapshot.data ?? [];
          
                      if (data.isEmpty) {
                        return Center(
                          // TODO: Maybe make this into a button for adding a new user list
                          child: Text(
                            "Add a new list",
                            style: TextStyle(
                              color: Colors.white,
                            ),
                            ),
                        );
                      }
          
                      return ListView.builder(
                        key: listKey,
                        shrinkWrap: true,
                        physics: NeverScrollableScrollPhysics(),
                        itemCount: data.length, 
                        itemBuilder: (context, index) {
          
                          final userList = data[index];
          
                          return NavListTile(
                            title: userList.name!, 
                            listID: userList.id, 
                            userPos: userList.position,
                            selectedTabIndex: selectedTabIndex,
                            isUserList: true,
                            taskCount: listTaskCount[userList.id],
                          );
                        },
                      );
                    }
                  ),
                ]
              ),
            ),
          );
        }
      ),
    );
  }
}

//MARK: Nav List Tile
class NavListTile extends StatefulWidget {
  const NavListTile({
    super.key,
    required this.listID,
    required this.selectedTabIndex,
    required this.title,
    this.isUserList = false,
    this.taskCount = 0,
    this.userPos,
  });


  final int listID;
  final int? userPos;
  final int? taskCount;
  final int selectedTabIndex;
  final String title;
  final bool isUserList;

  @override
  State<NavListTile> createState() => _NavListTileState();
}

class _NavListTileState extends State<NavListTile> {

  bool listRename = false;

  final MenuController _menuController = MenuController();

  final MenuController _subMenuController = MenuController();

  final FocusNode _subMenuFocusNode = FocusNode();

  PopupMenuItem commonMenuItem({
    VoidCallback? onTap,
    required String title,
  }) {

    return PopupMenuItem(
      mouseCursor: SystemMouseCursors.basic,
      onTap: onTap,
      child: Text(title, style: TextStyle(color: Colors.white)),
    );

  }


  @override
  Widget build(BuildContext context) {

    final AppDB db = context.read<AppDB>();

    //MARK: Nav list item
    return MenuAnchor(
      controller: _menuController,
      //* Dont worry about the delay, only happens in debug mode.
      builder: (context, controller, child) {

        return GestureDetector(
          onSecondaryTapDown: (details) {
            _menuController.open(position: details.localPosition);
          },
          child: ListTile(
            mouseCursor: SystemMouseCursors.basic,
            hoverColor: widget.listID == widget.selectedTabIndex ? Colors.grey.shade700 : Colors.grey.shade800,
            selected: widget.listID == widget.selectedTabIndex,
            selectedTileColor: Colors.grey.shade700,
            splashColor: Colors.transparent,
            // TODO: need something for indicating its in "editable mode" > dotted-line border/underscore
            // something like a lighter/dakrer background color could also work.
            title: TitleField(
              disableTextEditing: !listRename,
              onTapOutside: (event) {
            
                setState(() {
                  _menuController.close();
                  listRename = false;
                });
            
              },
              // Need to comment this if you dont want selectall immediately 
              // when tapping "Rename List" from secondray tap.
              requestFocus: listRename, 
              inputValue: widget.title,
              textSize: 16,
              onChange: (value) async {
            
                // skip if the value has not changed.
                if (value != widget.title) {
            
                  await db.updateList(
                    widget.listID,
                    name: Value(value),
                  );
            
                } 
            
                setState(() {
                  listRename = false;
                });
            
              },
            ),
            trailing: Text("${widget.taskCount ?? 0}"),
            onTap: listRename ? null : (){
          
              // notify provider on tab change
              context.read<NavController>().setNavListNameAndIndex(widget.title ,widget.listID);
                
            },
          ),
        );

      },
      //MARK: dropdown list 
      menuChildren: [

        // Rename list
        MenuItemButton(
          child: Text("Rename List"),
          onPressed: () {
            setState(() {
              listRename = true;
            });
          },
        ),

        // Share List
        MenuItemButton(
          child: Text("Share List"),
          // onPressed: () {}
        ),

        Divider(),

        // Move list to... >
        Focus(
          onFocusChange: (hasFocus) {
            if (!hasFocus) _subMenuController.close();
          },
          child: MenuAnchor(
            controller: _subMenuController,
            childFocusNode: _subMenuFocusNode,
            builder: (context, controller, child) {
          
              return MouseRegion(
                onEnter: (_) => _subMenuFocusNode.requestFocus(),
                child: TextButton(
                  focusNode: _subMenuFocusNode,
                  onPressed: () {
                    controller.isOpen ? controller.close() : controller.open();
                    
                  },
                  style: TextButton.styleFrom(
                    padding: EdgeInsetsDirectional.only(start: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadiusGeometry.circular(0)
                    ),
                    visualDensity: VisualDensity(vertical: 0.50),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("Move list to.."),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 12),
                        child: const Icon(Icons.arrow_right, size: 24),
                      ),
                    ],
                  )
                ),
              );
            },
            menuChildren: [
              // List of tabs to choose from.
              MenuItemButton(
                // style: 
                child: const Text("test"),
                onPressed: () {},
              ),
              MenuItemButton(
                child: const Text("test"),
                onPressed: () {},
              ),
            ],
          ),
        ),


        // Print List
        MenuItemButton(
          child: Text("Print List"),
          // onPressed: () {}
        ),
        
        // Email List
        MenuItemButton(
          child: Text("Email List"),
          // onPressed: () {}
        ),
        
        // Pin start //! What is this gonna do?
        MenuItemButton(
          child: Text("Pin Start"),
          // onPressed: () {}
        ),
        
        // Duplicate List
        MenuItemButton(
          child: const Text("Duplicate List"),
          onPressed: () async {


            await db.transaction(() async {

              // create new list
              final newList = await db.into(db.todoLists).insertReturning(TodoListsCompanion.insert(
                name: Value("${widget.title}(copy)"),
                position: widget.userPos!, 
              ));

              // call the function to copy tasks to new list id.
              await db.copyingTasksToList(
                fromListID: widget.listID,
                toListID: newList.id,
              );

            });
            
          },
        ),


        //! DEV: Remove leftover tasks 
        // commonMenuItem(title: "DEV: Delete leftover tasks",
        // onTap: () async {
        //   await (db.delete(db.tasks)..where((task) => task.listsId.equals(33))).go();
        // }
        // ),

        //! DEV: Remove all user lists
        // commonMenuItem(
        //   title: "DEV: Delete All User Lists",
        //   onTap: () async {
        //     await (db.delete(db.todoLists)..where((list) => list.id.isBiggerThanValue(3))).go();
        //   }
        // ),

        Divider(),

        // Remove List
        MenuItemButton(
          child: Text("Delete List"),
          onPressed: () async {

            // TODO: call db - should I delete or add it to history? Undo in case you regret or change your mind. 

            showDialog(
              context: context,
              builder: (BuildContext context) {
                //! Issue: need to style it
                return AlertDialog(
                  title: Text("You want to delete: ${widget.title}?"),
                  actions: [
                    TextButton(
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadiusGeometry.circular(5)
                        )
                      ),
                      onPressed: () async {

                        await db.transaction(() async {

                          // choose to switch to nearest user list first if available if not then Tasks tab(3) 
                          final availableLists = await (db.select(db.todoLists)
                          ..where((list) => list.id.isBiggerThanValue(3))
                          ..orderBy([(list) => OrderingTerm.asc(list.id)]))
                          .get();


                          TodoList? targetTabIndex;

                          if (availableLists.isNotEmpty) {
                            final currentIndex = availableLists.indexWhere((e) => e.id == widget.listID);


                            // Picks one neighbour: prefer the one after, fall back to the one before
                            final neighbour = availableLists.elementAtOrNull(currentIndex + 1) ??
                            (currentIndex > 0 ? availableLists.elementAtOrNull(currentIndex - 1) : null);


                            if (neighbour != null) {
                              targetTabIndex = neighbour;
                            }
                          }

                          
                          // If no available tab, fall back to Tasks tab(3)
                          targetTabIndex ??= TodoList(id: 3, name: "Tasks", position: 0); 


                          // Switch to an available tab/list
                          if (!mounted) return print("not mounted");
                          context.read<NavController>().setNavListNameAndIndex(targetTabIndex.name!, targetTabIndex.id);
                          Navigator.of(context).pop();


                          // Delete list and related tasks
                          try {
                            await (db.delete(db.todoLists)..where((list) => list.id.equals(widget.listID))).go();
                            await (db.delete(db.tasks)..where((task) => task.listsId.equals(widget.listID))).go();
                          } catch (e) {
                            print("Delete failed: $e");
                          }

                        });


                      },
                      child: Text("Delete")
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadiusGeometry.circular(5)
                        )
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text("Cancel")
                    ),
                  ],
                );
              }
            );


          },
        ),
      ],
    );
  }
}

//MARK: Main Page
//TODO maybe rename to something else, main panel? Task panel/list?
class MainPage extends StatefulWidget {
  const MainPage({
    super.key,
    this.onTap,
  });

  final Function()? onTap; //! What is this for? Am I using it? Cant seems to find it.

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {

  
  

  Stream<Map<String, List<Task>>> getTaskStream(int listID, AppDB db) {
    switch (listID) {
      case SpecialLists.myDay: return db.watchMyDayTasks().map((tasks) => tasks.separateCompleted() );
      case SpecialLists.important: return db.watchStarredTasks().map((tasks) => tasks.separateCompleted() );
      default: return db.watchTasksByListId(listID).map((tasks) => tasks.separateCompleted() );
    }
  }

  @override
  Widget build(BuildContext context) {
    
    final db = context.read<AppDB>();

    final (int, String) nav = context.select<NavController, (int, String)>((nav) => (nav.navIndex, nav.navListName));
    
    final int navIndex = nav.$1;
    final String navListName = nav.$2;
  
    return Expanded(
      child: MenuAnchor(
        style: MenuStyle(
          alignment: Alignment.centerLeft,
        ),
        menuChildren: [
          //TODO: add an section line | which means a whole new listview
          /* 
          * Look at notion notes or keep notes for more details. 
          tldr: Repeated tasks that are not on the same week will not be shown together.
          Tasks:
            First section - This week:
              -task 1
            Second section - Later:
              -task 2
              -task 3

          Completed Tasks:
            - task 0
           */
          MenuItemButton(
            onPressed: () {
              print("Added an section line");
            },
            child: Text("Add an section line")
          ),
          
          //TODO: finish this
          MenuItemButton(
            onPressed: () {
              print("pressing menu item 1 - list background");
            },
            child: Text("Keep tasks off from My Day")
          )
        ],
        builder: (context, controller, child) {
          return GestureDetector(
            onSecondaryTapDown: (details) {
              controller.isOpen ? controller.close() : controller.open(position: details.localPosition);
            },
            child: CustomPanel(
              bgColorPanel: Colors.black,
              sidePanelWidth: null,
              topBar: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.home),
                      
                      //TODO: add a onHover effect. Shows that it is selectable
                      // ID from database > 3 == user lists.
                      Expanded(
                        child: navIndex > 3
                        ? TitleField(
                          inputValue: navListName,
                          selectAllOnFocus: true,
                          onChange: (newName) async {
                            
                            // Update NavController variable - currentListName
                            context.read<NavController>().setListName(newName);
            
                            // Update the db with the new list name.
                            await db.updateList(
                              navIndex,
                              name: Value(newName),
                            );
            
                          },
                        )
                        :Text(
                          navListName,
                          style: TextStyle(
                            fontSize: 26,
                            color: Colors.white,
                            overflow: TextOverflow.ellipsis
                          ),
                        ),
                      ),
                      
            
                      Icon(Icons.swap_vert),
                      Icon(Icons.lightbulb),
                      //TODO: Very slow, how can I fix it? I guess make my own no need to make it complicated, just a window and a list of items.
                      //try overriding the animation for this widget, is that even possible?
                      DropdownButton2(
                        customButton: const Icon(
                          Icons.more_vert
                        ),
                        onChanged: (value) {
                          
                        },
                        items: [
                          DropdownMenuItem(
                            onTap: () {
                              setState(() {
                                //TODO: find current todoList id
                                //TODO: DELETE list from database + update ui
                                // widget.database.delete();
                              });
                            },
                            child: Text("Delete List"),
                          )
                        ],
                        //TODO: Finish the styling
                        dropdownStyleData: DropdownStyleData(
                          width: 160,
                        ),
                      )
                    ],
                  ),
                  if (navIndex == 1) Text("Current Date"), //TODO: Change to actual current Date and change when it's an new day
                ],
              ),
              bottomBar: AddTask(
                onSubmitted: (title) async {
            
                  await db.transaction(() async {
            
                    final row = await db.getMaxPositionAndCountTaskOrList(getTaskMaxPos: true);
            
                    final newPosition = row.maxPos + 1000;
                    // final size = row.count - 3;
                
                    await db.insertTask(
                      title: title,
                      listID: navIndex < SpecialLists.tasks ? SpecialLists.tasks : navIndex,
                      addedToMyDay: navIndex == SpecialLists.myDay ? true : false,
                      isStarred: navIndex == SpecialLists.important ? true : false,
                      position: newPosition,
                    );
            
                  });
            
              
                },
              ),
              //MARK: Task items
              child: Material(
                type: MaterialType.transparency,
                child: StreamBuilder(
                  stream: getTaskStream(navIndex, db),
                  builder: (context, snapshot) {
            
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          "Error: ${snapshot.error}",
                          style: TextStyle(
                            color: Colors.white,
                          ),
                        ),
                      );
                    }
            
                    final Map<String, List<Task>> data = snapshot.data ?? {};
            
                    if (data.isEmpty) {
                      return Center(
                        child: Text(
                          "No tasks found. Add tasks to the list!",
                          style: TextStyle(
                            color: Colors.white,
                          ),
                          ),
                      );
                    }
            
                    final List<Task> tasks = data["tasks"] ?? [];
                    final List<Task> completedTasks = data["completedTasks"] ?? [];
            
                    return ReorderableTaskList(
                      listID: navIndex,
                      tasks: tasks,
                      completedTasks: completedTasks,
                    );
            
                  }
                ),
              ),
            ),
          );
        }
      ),
    );
  }
}

class ReorderableTaskList extends StatefulWidget {
  const ReorderableTaskList({
    super.key,
    required this.listID,
    required this.tasks,
    required this.completedTasks,
  });

  final List<Task> tasks;
  final List<Task> completedTasks;
  final int listID;

  @override
  State<ReorderableTaskList> createState() => _ReorderableTaskListState();
}

class _ReorderableTaskListState extends State<ReorderableTaskList> {

  bool hideCompleted = false;
  
  late List<Task> _tasks;
  late List<Task> _completedTasks;

  late bool taskPanelState;

  bool _isDragging = false;

  late final AppDB db;

  @override
  void initState() {
    super.initState();
    db = context.read<AppDB>();
    _tasks = List.of(widget.tasks);
    _completedTasks = List.of(widget.completedTasks);
  }

  @override
  void didUpdateWidget(covariant ReorderableTaskList old) {
    super.didUpdateWidget(old);
    if (!_isDragging) {
      _tasks = List.of(widget.tasks);
      _completedTasks = List.of(widget.completedTasks);

    }
  }
  
  Future<void> _persistMove(AppDB db, Task task, int? prev, int? next, int? prevID, int? nextID) async {

    int newPosition;

    if (prev == null) {
      print("no top neighbor");
      newPosition = (next! / 2).round();
    } else if (next == null) {
      print("no bottom neighbor");
      newPosition = prev + 1000;
    } else {
      newPosition = ((prev + next) / 2).round();
      if ( (newPosition - prev).abs() <= 10 || (next - newPosition).abs() <= 10 ) {
        
        print("renormalize tasks position");
        final (int prevNewPos, int nextNewPos) = await db.renormalizeAllTaskPosition(prevID, nextID);
        return _persistMove(db, task, prevNewPos, nextNewPos, null, null);
      }
    }
    print("update task position");
    return db.updateTask(
      task.id,
      position: Value(newPosition),
    );
  }

  @override
  Widget build(BuildContext context) {

    taskPanelState = context.select<NavController, bool>((state) => state.showTaskPanel);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReorderableListView.builder(
            buildDefaultDragHandles: false,
            onReorderStart: (oldIndex) => setState(() =>_isDragging = true),
            onReorderEnd: (newIndex) => setState(() => _isDragging = false),
            onReorder: (oldIndex, newIndex) async {

              setState(() {

                if (oldIndex < newIndex) newIndex -= 1;
              
                // final newTaskIndex = newIndex ~/2; // the actual task index because of the separator.
                // final oldTaskIndex = oldIndex ~/2;                

                //! might not need to do this.
                final Task movedTask = _tasks.removeAt(oldIndex);
                _tasks.insert(newIndex, movedTask);


                // fetch the movedTask's neighbors position 
                final prev = newIndex > 0 ? _tasks[newIndex - 1].position : null;
                final next = newIndex < _tasks.length - 1? _tasks[newIndex + 1].position : null;
                
                // neighbor id of prev, next
                final prevID = prev != null ? _tasks[newIndex - 1].id : null;
                final nextID = next != null ? _tasks[newIndex + 1].id : null;

                _persistMove(db, movedTask, prev, next, prevID, nextID);


              });

            }, 
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            // itemCount: math.max(0, _tasks.length * 2 - 1),
            itemCount: _tasks.length,
            itemBuilder: (context, index) {
            
              // Separator between the tasks
              // if (index.isOdd) {
              //     return IgnorePointer(key: ValueKey(index), child: SizedBox(height: 8,));
              // }

              // final itemIndex = index ~/2;
              // final Task task = _tasks[itemIndex];
              final Task task = _tasks[index];
              final bool isSelected = context.watch<NavController>().currentTaskID == task.id;

      
              return ReorderableDragStartListener(
                index: index,
                key: ValueKey(task.id),
                //TODO: fix white background/+color when dragging
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 0, 8.0), // Separator for now.
                  child: TaskListItem(
                    task: task,
                    isSelected: isSelected,
                    taskPanelState: taskPanelState,
                    db: db,
                  ),
                ),
              );
            },

          ),
          //TODO: Need to remember if to hide or show completed per list. Save to user settings(will have that later)
          Visibility(
            visible: _completedTasks.isEmpty ? false : true,
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    hideCompleted = !hideCompleted;
                  });
                },
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadiusGeometry.circular(7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    //! ISSUE: Remove the gap before the icon
                    Icon(hideCompleted ? Icons.keyboard_arrow_down_outlined :  Icons.keyboard_arrow_right_outlined),
                    Text("Completed ${_completedTasks.length}"),
                  ],
                ),
              ),
            ),
          ),
          //! BUG: why is it flickering when unchecking tasks? (Notion:BUG)
          Visibility(
            visible: _completedTasks.isEmpty ? false : hideCompleted,
            child: ListView.separated(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              itemCount: _completedTasks.length,
              itemBuilder: (context, index) {
              
                final Task task = _completedTasks[index];
                final bool isSelected = context.watch<NavController>().currentTaskID == task.id;

              
                return TaskListItem(
                  task: task,
                  isSelected: isSelected, 
                  taskPanelState: taskPanelState,
                  db: db,
                );
              },
              separatorBuilder: (context, index) {
                return SizedBox(height: 8,);
              },
            ),
          ),
        ],
      ),
    );
  }
}



//MARK: Task List Item
class TaskListItem extends StatefulWidget {
  const TaskListItem({
    super.key,
    required this.task,
    required this.isSelected,
    required this.taskPanelState,
    required this.db,
    });

  final Task task;
  final bool isSelected;
  final bool taskPanelState;
  final AppDB db;
  

  @override
  State<TaskListItem> createState() => _TaskListItemState();
}

class _TaskListItemState extends State<TaskListItem> {

  bool hovered = false;

  final MenuController _menuController = MenuController();
  
  final MenuController _moveTaskSubMenuController = MenuController();
  final MenuController _copyTaskSubMenuController = MenuController();
  
  final FocusNode _moveTaskSubMenuFocusNode = FocusNode();
  final FocusNode _copyTaskSubMenuFocusNode = FocusNode();

  List<TodoList> copyToList = [];
  List<TodoList> moveToList = [];

  Container circleDivider = Container(
    margin: EdgeInsets.symmetric(horizontal: 4),
    height: 3,
    width: 3,
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
  );

  @override
  Widget build(BuildContext context) {


    return MenuAnchor(
      controller: _menuController,
      builder: (context, controller, child) {
        return GestureDetector(
          onSecondaryTapDown: (details) {
            _menuController.open(position: details.localPosition);
          },
          child: MouseRegion(
            onEnter: (_) {
              setState(() {
                hovered = true;
              });
            },
            onExit: (_) {
              setState(() {
                hovered = false;
              });
            },
            child: Container(
              color: widget.isSelected && widget.taskPanelState ? Colors.grey.shade700.withAlpha(150) : 
              hovered ? Colors.grey.shade800.withAlpha(150) : Colors.grey.shade900.withAlpha(200),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Checkbox(       
                      value: widget.task.isDone,
                      hoverColor: Colors.transparent, //! not really working for the icon inside.
                      splashRadius: 0,
                      focusColor: Colors.transparent,
                      onChanged: (value) async {

                        final db = widget.db;

                        //* Does it matter if the task is gonna be completed or undo completed task?
                        //TODO: check if the task should be repeated. Then if panel is open, goto that.

                        //TODO: need to add different options for repeat in db. Only has daily, weekly and monthly.
                        //* Maybe ask Claude how I should do this.
                        
                        //TODO: Add this to task info panel as well afterwards its finished < doesnt work when completing the task there.
                        if (widget.task.repeat != null && (widget.task.isDone != null && widget.task.isDone == false) ) {
                          switch (widget.task.repeat) {
                            case "daily":
                              
                              //TODO: add an addtional paramter for the copytasktolist function, one for duedate.
                              await db.transaction(() async {

                                // copy repeated task
                                await db.copyTaskToList(
                                  taskID: widget.task.id,
                                  repeatDueDate: widget.task.dueDate!.add(Duration(days: 1)),
                                );

                                // complete/check old task
                                await db.updateTask(
                                  widget.task.id,
                                  isDone: Value(true),
                                );
                              });
                              break;
                            case "weekdays":
                              //do something
                              break;
                            case "weekly":
                              //do something
                              break;
                            case "monthly":
                              //do something
                              break;
                            case "yearly":
                              //do something
                              break;
                            case "custom":
                              //do something
                              break;
                          }
                        } else {
                          
                          //* do this if task repeat is null
                          await db.updateTask(
                            widget.task.id, 
                            isDone: Value(value!),
                          );

                        }
                        
                        
                      }
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                    
                        context.read<NavController>().toggleRightPanel(
                          state: !widget.taskPanelState,
                          taskID: widget.task.id,
                        );
                            
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          
                          // Title
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            // padding: const EdgeInsets.fromLTRB(240, 16, 0, 16),
                            child: Text(
                              widget.task.title,
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          // MARK: Subtitles 
                          Row(
                            //TODO: fix the gap between the subtitles.
                            spacing: 4.0,
                            children: [
                              
                              // Nav List Name
                              Text(
                                //TODO: Change to list name.
                                "${widget.task.listsId}",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                              
                              //TODO: Need an more inituitive way to implement the divider, maybe I should use an indexbuilder.
                              //* or how I did it with reorderablelistview builder separator < or how they did it.
                              //* maybe check whats availble and then draw the layout.
                              

                              // Subtitle - Due Date 
                              if (widget.task.dueDate != null)
                                Row(
                                  children: [
                                    circleDivider,
                                    Icon(
                                      Icons.calendar_month_outlined,
                                      size: 16,
                                     color: DateTime.now().difference(widget.task.dueDate!).inDays >= 1 
                                        ? Colors.red 
                                        : const Color.fromARGB(255, 119, 178, 226),
                                    ),
                                    SizedBox(width: 1),
                                    Text(
                                      DateFormat("EEE, d MMM").format(widget.task.dueDate!),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: DateTime.now().difference(widget.task.dueDate!).inDays >= 1 
                                        ? Colors.red 
                                        : const Color.fromARGB(255, 119, 178, 226),
                                      ),
                                    ),
                                    SizedBox(width: 1),
                                    // Subtitle - Repeat
                                    if (widget.task.repeat != null)
                                      Icon(
                                        Icons.repeat_outlined, 
                                        size: 16, 
                                        color: DateTime.now().difference(widget.task.dueDate!).inDays >= 1 
                                        ? Colors.red 
                                        : const Color.fromARGB(255, 119, 178, 226),
                                      ),
                                  ]
                                ),
                              
                              
                              // Subtitle - Reminder 
                              if (widget.task.reminder != null)
                                Row(
                                  children: [
                                    circleDivider,
                                    Icon(
                                      Icons.notifications_none_outlined, 
                                      size: 16, 
                                      color: DateTime.now().difference(widget.task.reminder!).inSeconds > 1 
                                      ? Colors.red
                                      : const Color.fromARGB(255, 119, 178, 226) 
                                    ),
                                    SizedBox(width: 1),
                                    Text(
                                      DateFormat("EEE, d MMM").format(widget.task.reminder!),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: DateTime.now().difference(widget.task.reminder!).inSeconds > 1 
                                        ? Colors.red
                                        : const Color.fromARGB(255, 119, 178, 226) ,
                                      ),
                                    ),
                                  ],
                                ),

                              // Subtitle - Notes 
                              if (widget.task.notes != null)
                                Row(
                                  children: [
                                    circleDivider,
                                    Icon(
                                      Icons.note_outlined, 
                                      size: 16, 
                                      color: Colors.white
                                    ),
                                  ],
                                ),

                              // Subtitle - Tags 
                            ],
                          ),
                  
                        ],
                      ),
                    ),
                  ),
                  Icon(
                    Icons.star_border_outlined,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        );
      },

      //MARK: Task menuanchor - options
      menuChildren: [
        
        //MARK: Add to My day (copy task to here I guess) (If created in my day tab then copy it to Tasks as well)
        MenuItemButton(
          leadingIcon: Icon(Icons.wb_sunny_outlined),
          onPressed: () async {

            await widget.db.updateTask(
              widget.task.id, 
              addedToMyDay: Value(!(widget.task.addedToMyDay ?? true))
            );

          },
          child: Text((widget.task.addedToMyDay ?? false) ? "Remove from My Day" : "Add to My Day")
        ),

        //MARK: Mark as Important (copy task)
        //! Issue: Might need another column in DB for Important.
        MenuItemButton(
          leadingIcon: Icon(Icons.star_border),
          onPressed: () async {
            
            await widget.db.updateTask(
              widget.task.id,
              isStarred: Value( !(widget.task.isStarred ?? true)),
            );
          },
          child: Text( (widget.task.isStarred ?? false) ? "Remove importance" : "Mark as Important")
        ),

        //MARK: Mark as completed
        MenuItemButton(
          leadingIcon: Icon(Icons.check_circle_outline_outlined),
          onPressed: () async {

            await widget.db.updateTask(
              widget.task.id,
              isDone: Value(!widget.task.isDone!)
            );

          },
          child: Text("Mark as ${ widget.task.isDone! ?"Not Completed" : "Completed"}")
        ),
        
        Divider(),
        
        //MARK: Due Today - Add todays date and add to myday
        MenuItemButton(
          leadingIcon: Icon(Icons.today_outlined),
          onPressed: () async {

            final taskDate = widget.task.dueDate;
            final today = DateTime.now();
            
            if (taskDate != null && taskDate.day == today.day) return;

            await widget.db.updateTask(
              widget.task.id,
              addedToMyDay: Value(true),
              dueDate: Value(today),
            );
            
          },
          child: const Text("Due Today")
        ),

        //MARK: Due Tomorrow - Add tomorrows date
        MenuItemButton(
          leadingIcon: Icon(Icons.next_week_outlined),
          onPressed: () async {

            final taskDate = widget.task.dueDate;
            final DateTime tomorrow = DateTime.now().add(Duration(days: 1));

            if (taskDate != null && taskDate.day == tomorrow.day) return;

            await widget.db.updateTask(
              widget.task.id,
              dueDate: Value(tomorrow),
            );
          },
          child: const Text("Due Tomorrow")
        ),

        //MARK: Remove Due Date - show if due date exist
        if (widget.task.dueDate != null)
        MenuItemButton(
          leadingIcon: Icon(Icons.event_busy_outlined),
          onPressed: () async {
            
            final taskDate = widget.task.dueDate;
            final today = DateTime.now();

            // remove from myday if due date is today else leave it
            final removeFromMyDay = taskDate!.day == today.day ? Value(false) : null;

            //! what kind of behaviour do I want?
            /*
            * Remove it regardless?
            * (For now) Remove it from myday only if the due date is the same as today.
            * Popup that ask if you want to remove it from myday as well if its in there.
            */


            await widget.db.updateTask(
              widget.task.id,
              addedToMyDay: removeFromMyDay,
              dueDate: Value(null)
            );

          },
          child: const Text("Remove Due Date")
        ),

        
        Divider(),
        
        // Create new list from this task - create new list then move the task to it.
        MenuItemButton(
          leadingIcon: Icon(Icons.format_list_bulleted_add),
          onPressed: () async {

            final newList = await widget.db.transaction(() async {
              
              final row = await widget.db.getMaxPositionAndCountTaskOrList(getListMaxPos: true);

              final newPosition = row.maxPos + 1000;
              final size = row.count - 3;

              final newList = await widget.db.into(widget.db.todoLists).insertReturning(TodoListsCompanion.insert(
                name: Value("Untitled list ${size + 1}"),
                position: newPosition,
              ));

              await widget.db.updateTask(
                widget.task.id,
                listID: Value(newList.id),
              );
              return newList;
            });

            await widget.db.watchTasksByListId(newList.id).first;

            //! weird flicker when switching to the new list
            if (!mounted) return print("not mounted: create new list from this task");
            context.read<NavController>().setNavListNameAndIndex(newList.name!, newList.id);

          },
          child: const Text("Create new list from this task")
        ),

        //MARK: Move task to..  - show a list of lists to move to.
        //TODO: on hover and hold for 3-5 seconds open list.
        Focus(
          onFocusChange: (hasFocus) {
            if (!hasFocus) _moveTaskSubMenuController.close();
          },
          child: MenuAnchor(
            controller: _moveTaskSubMenuController,
            childFocusNode: _moveTaskSubMenuFocusNode,
            builder: (context, controller, child) {
              return MouseRegion(
                onEnter: (event) => _moveTaskSubMenuFocusNode.requestFocus(),
                child: TextButton(
                  focusNode: _moveTaskSubMenuFocusNode,
                  style: TextButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadiusGeometry.circular(0)
                    ),
                    padding: EdgeInsetsDirectional.only(start: 4, end: 8),
                    visualDensity: VisualDensity(vertical: 0.5),
                  ),
                  onPressed: () async {
                    moveToList = await (widget.db.select(widget.db.todoLists)..where((list) => list.id.isBiggerOrEqualValue(3))).get();
                    setState(() {
                      controller.isOpen ? controller.close() : _moveTaskSubMenuController.open();
                    });
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      const Icon(Icons.move_up_outlined, size: 24),
                      const Text("  Move task to.. "),
                      SizedBox(width: 60),
                      const Icon(Icons.arrow_right_outlined, size: 24),
                    ],
                  ),
                ),
              );
            },
            menuChildren: [
              //TODO: populate with db lists
              // List of tabs to choose

              for (var list in moveToList) 
              if (list.id != widget.task.listsId) MenuItemButton(
                onPressed: () async {
                  
                  await widget.db.updateTask(
                    widget.task.id,
                    listID: Value(list.id),
                  );

                },
                child: Text("${list.name}"),
              ),

            ],
          ),
        ),

        //MARK: Copy task to..  - show a list of lists to copy to.
        Focus(
          onFocusChange: (hasFocus) {
            if (!hasFocus) _copyTaskSubMenuController.close();
          },
          child: MenuAnchor(
            controller: _copyTaskSubMenuController,
            childFocusNode: _copyTaskSubMenuFocusNode,
            builder: (context, controller, child) {
              return MouseRegion(
                onEnter: (event) => _copyTaskSubMenuFocusNode.requestFocus(),
                child: TextButton(
                  focusNode: _copyTaskSubMenuFocusNode,
                  style: TextButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadiusGeometry.circular(0)
                    ),
                    padding: EdgeInsetsDirectional.only(start: 4, end: 8),
                    visualDensity: VisualDensity(vertical: 0.5),
                  ),
                  onPressed: () async {

                    copyToList = await (widget.db.select(widget.db.todoLists)..where((list) => list.id.isBiggerOrEqualValue(3))).get();
                    setState(() {
                      controller.isOpen ? controller.close() : _copyTaskSubMenuController.open();
                    });
                    
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      const Icon(Icons.copy, size: 24),
                      const Text("  Copy task to.. "),
                      SizedBox(width: 60),
                      const Icon(Icons.arrow_right_outlined, size: 24),
                    ],
                  ),
                ),
              );
            },
            menuChildren: [
              //TODO: populate with db lists
              // List of tabs to choose

              for (var list in copyToList) MenuItemButton(
                onPressed: () async {
                  
                  await widget.db.copyTaskToList(
                    taskID: widget.task.id,
                  );

                },
                child: Text("${list.name}"),
              ),

            ],
          ),
        ),
        
        Divider(),
        //MARK: Delete Main Task
        MenuItemButton(
          style: ButtonStyle(
            splashFactory: NoSplash.splashFactory,
          ),
          leadingIcon: Icon(Icons.delete_outline),
          onPressed: () {
            
            //TOOD: Make this into a widget/function
            showDialog(
              context: context,
              builder: (BuildContext context) {
                return AlertDialog(
                  content: Text("You want to delete: ${widget.task.title}?", style: TextStyle(color: Colors.white)),
                  backgroundColor: Colors.grey.shade900,
                  actions: [
                    TextButton(
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadiusGeometry.circular(4)
                        ),
                        backgroundColor: Colors.red,
                      ),
                      onPressed: () async {
                        final AppDB db = widget.db;

                        context.read<NavController>().toggleRightPanel(
                          state: false,
                        );

                        Navigator.of(context).pop();
                        
                        try {
                          await db.deleteTask(widget.task.id);
                        } catch (e) {
                          print(e);
                        }
                      },
                      child: const Text("Delete", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white))
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadiusGeometry.circular(4)
                        ),
                        backgroundColor: Colors.grey
                      ),
                      onPressed: () {

                        Navigator.of(context).pop();

                      },
                      child: const Text("Cancel", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white))
                    ),
                  ],
                );
              }
            );

          },
          child: Text("Delete Task")
        ),
      ],
    );
  }
}