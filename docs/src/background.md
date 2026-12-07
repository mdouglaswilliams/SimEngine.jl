# Background

The study of simulation is multidisciplinary with significant inputs from the following
disciplines:

- Modeling and Simulation (M&S)
- Analysis
- Computer Science
- Mathematics

## Modeling and Simulation

*Modeling and Simulation* (M&S) is the use of models, including simulations, to develop
and analyze data as a basis for decision making. Today, M&S is generally considered a
discipline in its own right — particularly by its practitioners. However, its roots are
multidisciplinary — including Industrial Engineering, Operations Research, Computer
Science, and Mathematics — and it is applicable to essentially any discipline.

Although the terms 'modeling' and 'simulation' are often used as synonyms within
disciplines that apply M&S as a tool, within the discipline of M&S they are treated as
separate concepts.

```text
      _________________________
     /                         \
    |  Modeling and Simulation  |
     \_________________________/
          |               |
          |               |
    subdiscipline         |
          |               |
      ____v_____          |
     /          \         |
    |  Modeling  |  subdiscipline
     \__________/         |
              |           |
              |           |
            __v___________v__
           /                 \
          |     Simulation    |
           \_________________/

```

### Modeling

*Modeling* (as a subdiscipline of Modeling and Simulation) is the purposeful abstraction
of a concept or observable phenomenon, typically in order to retain only information that
is relevant for a particular purpose.

A *process* is a set of interdependent and linked tasks that use resources to produce a
given result. These tasks may be performed by people, machines, nature, or any other type
of agent. The resources used may be time, money, energy, material, etc.

A *system* is a set of interdependent parts that form an integrated whole. Systems have:

- _structure_ — defined by its parts and their composition;
- _interconnectivity_ — relationships among its parts; and
- _behavior_ — generally specified by one or more processes.

A *model* is a representation of a referent process or system. The model should be scoped
to the analysis it is to support. Irrelevant details should be ignored, and relevant
details should be abstracted to the appropriate level. A taxonomy of models is shown
below.

```text
                                _____________
                               /             \
                              |     model     |
                               \______________/
                                  |  |  |  |
        +-------------------------+  |  |  +-------------------------+
        |                            |  |                            |
        |                  +---------+  +------+                     |
        |                  |                   |                     |
  ______v_____        _____v____        _______v______        _______v_______
 /            \      /          \      /              \      /               \
|  conceptual  |    |  physical  |    |  mathematical  |    |  computational  |
|     model    |    |    model   |    |      model     |    |      model      |
 \____________/      \__________/      \______________/      \_______________/

```

A *conceptual model* is a model used to describe a system concept for the purposes of
concept exploration and elaboration. No formal representation is required — although such
formal representations, such as the Unified Modeling Language (UML), do exist — and
diagrams, outlines, text, etc. are often used.

It can be argued that any engineering development — including software and business
processes — is a conceptual modeling effort.

A *physical model* is a physical representation of a referent system that can be used to
analyze physical aspects of a system.

A *mathematical model* is a mathematical representation of a referent process or system.

A *computational model* is a representation of a referent process or system expressed as a
computer program.

### Simulation

*Simulation* (as a subdiscipline of Modeling and Simulation) is the application of a model
over time and possibly space.

A *simulation* is a computational model that abstracts time, and possibly space, in some
specific manner.

```text
      _______
     /       \
    |  model  |
     \_______/
         |
         |
  _______v_______
 /               \
|  computational  |
|      model      |
 \_______________/
         |
         |
    _____v______
   /            \
  |  simulation  |
   \____________/

```

Other types of models support the development of simulations by supplying concepts, data,
and equations.

```text
                                _____________
                               /             \
                              |     model     |
                               \______________/
                                  |  |  |  |
        +-------------------------+  |  |  +-------------------------+
        |                            |  |                            |
        |                  +---------+  +------+                     |
        |                  |                   |                     |
  ______v_____        _____v____        _______v______        _______v_______
 /            \      /          \      /              \      /               \
|  conceptual  |    |  physical  |    |  mathematical  |    |  computational  |
|     model    |    |    model   |    |      model     |    |      model      |
 \____________/      \__________/      \______________/      \_______________/
         .                 .                   .                     |
      concepts           data              equations                 |
         .                 .                   .                     |
         .                 +.........+  +......+                     |
         .                           .  .                            |
         +........................+  +  +  +-------------------------+
                                  .  .  .  |
                                __v__v__v__v__
                               /              \
                              |   simulation   |
                               \______________/

```

A taxonomy of simulations based on the method of time abstraction is shown below.

```text
                               ____________
                              /            \
                             |  simulation  |
                              \____________/
                                  |  |  |
           +----------------------+  |  +-----------------+
           |                         |                    |
  _________v_________        ________v_______        _____v______
 /                   \      /                \      /            \
|  (fixed) time step  |    |  discrete event  |    |  continuous  |
|      simulation     |    |    simulation    |    |  simulation  |
 \___________________/      \________________/      \____________/
                                     |                    |
                                     +-------+      +-----+
                                             |      |
                                           __v______v___
                                          /             \
                                         |    hybrid     |
                                         |  simulation   |
                                          \_____________/

```

A *(fixed) time step* simulation advances time by either fixed or varying time steps and
executes the complete model at each time step. The model is specified in terms of time or
delta time (from the previous time). This is the simplest time abstraction and is often
used for simple games or visualizations where graphical aesthetics are more important than
analytical results.

A *discrete-event simulation* advances time in arbitrary time steps and only executes the
event(s) scheduled for that time. This is the type of simulation most often used for
process or system analysis. One or more event lists maintain a list of the events
scheduled to be executed.

A *continuous simulation* advances time using some numerical integration technique. The
model itself is specified as a set of differential equations.

A *hybrid simulation* combines discrete-event and continuous simulations.

A taxonomy of simulations based on mathematical abstractions:

- _deterministic_ — produces the same results for each set of inputs;
- _stochastic_ — produces varying, but statistically relevant, results based on the
  statistical distributions of the inputs; and
- _chaotic_ — produces (possibly widely) varying results for each set of inputs.

We are primarily interested in stochastic simulations.

A taxonomy based on level of detail or fidelity:

- _analytic_ — a high-level (generally deterministic) model of the first-order effects
  of a system
- _dynamic_ — models all relevant effects for the required analysis of a system
  - _stochastic_ — multiple Monte Carlo runs to produce statistically relevant results
  - _parametric sweep_ — steps through model parameters to determine range of results
- _emulative_ — models down to the fundamental components of a system

### Analysis

*Analysis* generically refers to any method for data analysis.

*Data Analysis* (or analysis of data) is the process of inspecting, cleaning,
transforming, and modeling data with the goal of highlighting useful information,
suggesting conclusions, and supporting decision making. Data Analysis has multiple facets
and approaches, encompassing diverse techniques under a variety of names in different
business, science, and social science domains.

Some specific areas of analysis that are of interest to us include:

- Design of Experiments
- Simulation Requirements
- Parametric Analysis
- Statistical Analysis
  - Monte Carlo Analysis
- Resource Analysis
  - Open Loop
  - Closed Loop

An *experiment* is the process of making an observation.

A *sample space* is a set of possible outcomes for an experiment.

A *sample* is the outcome of an experiment.

### Computer Science

Our primary focus is on how we — as computer scientists — can support the Modeling and
Simulation and Analysis domains in the use of simulations for decision making.

```text
                                  __________________
                                 /                  \
                                |  Computer Science  |
                                 \__________________/
                                     |   |   |   |
                                     |   |   |   |
        +----------------------------+   |   |   +-------------------------+
        |                      +---------+   +--------+                    |
        |                      |                      |                    |
  ______v______        ________v________        ______v______        ______v_______
 /             \      /                 \      /             \      /              \
|  Programming  |    |  Algorithms and   |    |  Programming  |    |   Artificial   |
|               |    |  Data Structures  |    |   Languages   |    |  Intelligence  |
 \_____________/      \_________________/      \_____________/      \______________/
                                                    |   |
                                                    |   |
                                               +----+   +----------+
                                               |                   |
                                            ___v___        ________v________
                                           /       \      /                 \
                                          |  Julia  |    |  Domain Specific  |
                                          |         |    |     Languages     |
                                           \_______/      \_________________/

```

We won't specifically define these subdisciplines of Computer Science. We assume readers
are familiar with programming, algorithms and data structures, and programming
languages. A knowledge of Artificial Intelligence is not needed.

Programming is important because simulations are computational models that are expressed
as computer programs. Some very specific programming techniques — for example,
co-routines — are important for certain aspects of developing simulations.

Some specific algorithms and data structures are essential for efficient execution of
simulations. For example, there are several alternative data structures that can be used
to maintain event lists in discrete-event simulations — e.g., lists, skip lists, or
priority queues.

Programming languages not only give us specific programming languages — like the one
used here, Julia — but also give us the concept of domain-specific languages. A
domain-specific language (DSL) is a type of programming language or specification language
in software development and domain engineering dedicated to a particular problem domain,
a particular problem representation technique, and/or a particular solution technique.
In our case, the problem domain is the development and the analysis of results of
simulations.

### Mathematics

Mathematics underlies all of the above disciplines to some extent.

## Where SimEngine fits

SimEngine is a discrete-event simulation engine, and its macros form a small
domain-specific language embedded in Julia. The terms above map onto it like this:

| Concept | In SimEngine |
|:--------|:-------------|
| Event list | The simulation's list of scheduled events and processes, filled with [`@schedule`](@ref) and run in time order by [`start_simulation`](@ref) |
| Event | A function defined with [`@event`](@ref), which happens at an instant |
| Process | A function defined with [`@process`](@ref), written as sequential code that runs over simulated time using [`work`](@ref), [`hold`](@ref) and [`suspend`](@ref). Processes are coroutines (Julia tasks) |
| Resource | A [`Resource`](@ref), which processes [`request`](@ref) and [`release`](@ref), and which records its queue and utilization |
| Statistical analysis | [`Variable`](@ref)s and resources collect statistics as the simulation runs; [`print_stats`](@ref) and [`plot_history`](@ref) report them |
| Monte Carlo runs | Repeated, independently seeded runs of a model, each in its own [`@simulation`](@ref) |

SimEngine supports both the *event* view and the *process* view of discrete-event
simulation, and models can mix the two (see [Examples](examples.md)). Continuous and
hybrid simulation are not supported yet.
