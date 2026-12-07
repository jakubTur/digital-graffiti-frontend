import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/map_ui_button.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:provider/provider.dart';

class MapFilterCard extends StatelessWidget {
  const MapFilterCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<MapModel>(
      builder: (context, map, child) {
        if (!map.filtersVisible) return const SizedBox.shrink();

        return Positioned(
          left: 10,
          // sits right above the filters button.
          bottom: MapUiButton.extentOf(context),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 280,
              maxHeight: MediaQuery.of(context).size.height * 0.6,
            ),
            child: Card(
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter posts',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: map.toggleFilters,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Post age',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButton<PostAgeFilter>(
                        isExpanded: true,
                        value: map.ageFilter,
                        items: const [
                          DropdownMenuItem(
                            value: PostAgeFilter.all,
                            child: Text('All posts'),
                          ),
                          DropdownMenuItem(
                            value: PostAgeFilter.today,
                            child: Text('Today'),
                          ),
                          DropdownMenuItem(
                            value: PostAgeFilter.lastWeek,
                            child: Text('Last 7 days'),
                          ),
                          DropdownMenuItem(
                            value: PostAgeFilter.lastMonth,
                            child: Text('Last 30 days'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            map.setAgeFilter(value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Post author',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButton<PostAuthorFilter>(
                        isExpanded: true,
                        value: map.authorFilter,
                        items: const [
                          DropdownMenuItem(
                            value: PostAuthorFilter.all,
                            child: Text('Everyone'),
                          ),
                          DropdownMenuItem(
                            value: PostAuthorFilter.friends,
                            child: Text('Friends'),
                          ),
                          DropdownMenuItem(
                            value: PostAuthorFilter.strangers,
                            child: Text('Strangers'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            map.setAuthorFilter(value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Read status',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButton<PostReadFilter>(
                        isExpanded: true,
                        value: map.readFilter,
                        items: const [
                          DropdownMenuItem(
                            value: PostReadFilter.all,
                            child: Text('All posts'),
                          ),
                          DropdownMenuItem(
                            value: PostReadFilter.read,
                            child: Text('Read'),
                          ),
                          DropdownMenuItem(
                            value: PostReadFilter.unread,
                            child: Text('Unread'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            map.setReadFilter(value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
