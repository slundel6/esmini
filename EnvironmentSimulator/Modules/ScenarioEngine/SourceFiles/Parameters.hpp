/*
 * esmini - Environment Simulator Minimalistic
 * https://github.com/esmini/esmini
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 *
 * Copyright (c) partners of Simulation Scenarios
 * https://sites.google.com/view/simulationscenarios
 */

#pragma once

#include <string.h>
#include "pugixml.hpp"
#include "OSCParameterDeclarations.hpp"
#include <vector>
#include <stack>
#include <type_traits>

namespace scenarioengine
{
#define PARAMETER_PREFIX '$'

    class Parameters
    {
        template <typename T>
        static constexpr OSCParameterDeclarations::ParameterType ParameterTypeFor()
        {
            // is_same_v deduces if two types are same at compile-time
            if constexpr (std::is_same_v<T, int>)
            {
                return OSCParameterDeclarations::ParameterType::PARAM_TYPE_INTEGER;
            }
            else if constexpr (std::is_same_v<T, double>)
            {
                return OSCParameterDeclarations::ParameterType::PARAM_TYPE_DOUBLE;
            }
            else if constexpr (std::is_same_v<T, std::string> || std::is_same_v<T, const char*> || std::is_same_v<T, char*>)
            {
                return OSCParameterDeclarations::ParameterType::PARAM_TYPE_STRING;
            }
            else if constexpr (std::is_same_v<T, bool>)
            {
                return OSCParameterDeclarations::ParameterType::PARAM_TYPE_BOOL;
            }
            else
            {
                return OSCParameterDeclarations::ParameterType::PARAM_TYPE_NONE;
            }
        }

    public:
        Parameters()
        {
        }
        std::stack<int> paramDeclarationsSize_;  // original size first, then additional layered parameter declarations
        std::vector<OSCParameterDeclarations::ParameterStruct> catalog_param_assignments;
        OSCParameterDeclarations                               parameterDeclarations_;

        // ParameterDeclarations
        void        parseGlobalParameterDeclarations(pugi::xml_node osc_root);
        void        parseParameterDeclarations(pugi::xml_node declarationsNode, OSCParameterDeclarations* pd);
        std::string getParameter(std::string name);

        OSCParameterDeclarations::ParameterStruct* getParameterEntry(std::string name);
        int                                        setParameter(std::string name, std::string value);
        void                                       addParameterDeclarations(pugi::xml_node xml_node);
        void                                       CreateRestorePoint();
        void                                       RestoreParameterDeclarations();  // To what it was before addParameterDeclarations

        int         GetNumberOfParameters();
        const char* GetParameterName(int index, OSCParameterDeclarations::ParameterType* type);
        int         setParameterValueByString(std::string name, std::string value);

        // getParameterValue is generated only if not PARAM_TYPE_NONE or T == char* (which would be risky to pass...).
        // ...int> is just template mechanism to enforce the rule. ...= 0 means callers doesn't need to supply it.
        template <
            typename T,
            std::enable_if_t<ParameterTypeFor<T>() != OSCParameterDeclarations::ParameterType::PARAM_TYPE_NONE && !std::is_same_v<T, char*>, int> = 0>
        int getParameterValue(const std::string& name, T& value)
        {
            OSCParameterDeclarations::ParameterStruct* ps = getParameterEntry(name);
            if (!ps || ps->type != ParameterTypeFor<T>())
            {
                return -1;
            }

            // We request a value as const char*, only allowed it ps->value contains a string
            if constexpr (std::is_same_v<T, const char*>)
            {
                // holds_alternative checks if a std::variant holds that particular type, if yes returns true, else false
                if (!std::holds_alternative<std::string>(ps->value))
                {
                    return -1;
                }
                value = ps->str_value.c_str();
            }
            else  // Return value as is
            {
                const T* stored = std::get_if<T>(&ps->value);
                if (!stored)
                {
                    return -1;
                }
                value = *stored;
            }
            return 0;
        }

        // Same template syntax as getParameterValue
        template <typename T, std::enable_if_t<ParameterTypeFor<T>() != OSCParameterDeclarations::ParameterType::PARAM_TYPE_NONE, int> = 0>
        int setParameterValue(std::string name, T value)
        {
            OSCParameterDeclarations::ParameterStruct* ps = getParameterEntry(name);
            if (!ps || ps->type != ParameterTypeFor<T>())
            {
                return -1;
            }

            if constexpr (std::is_same_v<T, const char*> || std::is_same_v<T, char*>)
            {
                // If value == nullptr we return -1, else we convert value to std::string and calls templated function of std::string
                return value ? setParameterValue(name, std::string(value)) : -1;
            }
            else
            {
                ps->value = value;
                if constexpr (std::is_same_v<T, std::string>)
                {
                    ps->str_value = value;
                }
                else if constexpr (std::is_same_v<T, bool>)
                {
                    ps->str_value = value ? "true" : "false";
                }
                else
                {
                    ps->str_value = std::to_string(value);
                }
                ps->dirty = true;
                return 0;
            }
        }

        // What are we supposed to now, thats what im wondering. We forgot to pray for the angels, and the angels forgot to pray for us...

        std::string ResolveParametersInString(std::string str);

        // Use always this method when reading attributes, it will resolve any variables
        std::string ReadAttribute(pugi::xml_node, std::string attribute_name, bool required = false);

        // bool CheckAttribute(pugi::xml_node, std::string attribute);

        // Will clear all parameter declarations and assignements
        void Clear();

        // Log current set of parameter names and values
        void Print(std::string typestr);
    };
}  // namespace scenarioengine
